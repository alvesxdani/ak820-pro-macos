import CoreGraphics
import Foundation
import ImageIO

/// Como a imagem ocupa o quadrado da tela.
public struct Framing: Equatable, Sendable {
    /// `true` preenche a tela cortando as sobras; `false` mostra a imagem inteira com faixas pretas.
    public var fills = true
    public var zoom = 1.0
    /// Posição do corte, de 0 (esquerda/topo) a 1 (direita/base).
    public var x = 0.5
    public var y = 0.5

    public init() {}

    /// Retângulo da imagem num quadrado de lado `side`, com a origem no topo.
    public func rect(imageWidth: Double, imageHeight: Double, side: Double) -> CGRect {
        let ratios = (side / imageWidth, side / imageHeight)
        let scale = (fills ? max(ratios.0, ratios.1) : min(ratios.0, ratios.1)) * zoom
        let width = imageWidth * scale, height = imageHeight * scale
        func origin(_ slack: Double, _ position: Double) -> Double { slack * (slack >= 0 ? 0.5 : position) }
        return CGRect(x: origin(side - width, x), y: origin(side - height, y), width: width, height: height)
    }
}

/// Imagem ou GIF escolhido pelo usuário, já reduzido no tamanho e na quantidade de quadros.
public struct SourceImage: @unchecked Sendable { // CGImage é imutável
    public struct Frame {
        public let image: CGImage
        public let milliseconds: Int
    }

    public let frames: [Frame]
    /// Quadros do arquivo antes da redução.
    public let originalFrameCount: Int

    public enum LoadError: Error, CustomStringConvertible {
        case unreadable
        public var description: String { String(localized: "Não foi possível abrir esse arquivo como imagem.") }
    }

    /// Acima de `maxFrames`, escolhe quadros espaçados e soma os tempos dos que ficaram
    /// de fora, para manter a duração.
    public init(contentsOf url: URL, maxFrames: Int = ScreenAnimation.maxFrames) throws {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { throw LoadError.unreadable }
        let count = CGImageSourceGetCount(source)
        guard count > 0 else { throw LoadError.unreadable }
        originalFrameCount = count

        // O índice 0 de HEIC e afins pode vir com miniaturas ou fotos extras; só GIF, APNG e WebP animam.
        let delays = (0..<count).map { Self.milliseconds(source, $0) }
        guard count > 1, delays[0] != nil else {
            guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true, // respeita a rotação de fotos
                kCGImageSourceThumbnailMaxPixelSize: 1024,
            ] as CFDictionary) else { throw LoadError.unreadable }
            frames = [Frame(image: image, milliseconds: 100)]
            return
        }

        let kept = min(count, max(1, min(maxFrames, ScreenAnimation.maxFrames)))
        frames = try (0..<kept).map { index in
            let start = index * count / kept, end = (index + 1) * count / kept
            guard let full = CGImageSourceCreateImageAtIndex(source, start, nil),
                  let image = Self.reduced(full) else { throw LoadError.unreadable }
            return Frame(image: image, milliseconds: delays[start..<end].reduce(0) { $0 + ($1 ?? 100) })
        }
    }

    public func render(_ framing: Framing) -> ScreenAnimation {
        ScreenAnimation(frames: frames.map {
            ScreenAnimation.Frame(pixels: Self.pixels($0.image, framing), milliseconds: $0.milliseconds)
        })
    }

    private static func milliseconds(_ source: CGImageSource, _ index: Int) -> Int? {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
        let formats = [
            (kCGImagePropertyGIFDictionary, kCGImagePropertyGIFUnclampedDelayTime, kCGImagePropertyGIFDelayTime),
            (kCGImagePropertyPNGDictionary, kCGImagePropertyAPNGUnclampedDelayTime, kCGImagePropertyAPNGDelayTime),
            (kCGImagePropertyWebPDictionary, kCGImagePropertyWebPUnclampedDelayTime, kCGImagePropertyWebPDelayTime),
        ]
        for (format, unclamped, clamped) in formats {
            guard let values = properties?[format] as? [CFString: Any],
                  let seconds = (values[unclamped] ?? values[clamped]) as? Double else { continue }
            // Como nos navegadores: tempo de até 10 ms significa "não definido".
            return seconds <= 0.011 ? 100 : Int((min(seconds, 60) * 1000).rounded())
        }
        return nil
    }

    /// Limita a 384 px para 140 quadros não ocuparem memória demais.
    private static func reduced(_ image: CGImage) -> CGImage? {
        let scale = min(1, 384 / Double(max(image.width, image.height)))
        let width = max(1, Int(Double(image.width) * scale)), height = max(1, Int(Double(image.height) * scale))
        guard let context = context(width: width, height: height) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }

    private static func pixels(_ image: CGImage, _ framing: Framing) -> [UInt8] {
        let side = ScreenAnimation.side
        let context = context(width: side, height: side)!
        let rect = framing.rect(imageWidth: Double(image.width), imageHeight: Double(image.height), side: Double(side))
        // O Core Graphics conta o y a partir da base.
        context.draw(image, in: CGRect(x: rect.minX, y: Double(side) - rect.maxY, width: rect.width, height: rect.height))
        let rgba = context.data!.assumingMemoryBound(to: UInt8.self)
        var output = [UInt8]()
        output.reserveCapacity(ScreenAnimation.frameSize)
        for row in 0..<side {
            for column in 0..<side {
                let p = rgba + row * context.bytesPerRow + column * 4
                let value = UInt16(p[0] >> 3) << 11 | UInt16(p[1] >> 2) << 5 | UInt16(p[2] >> 3)
                output.append(UInt8(value & 0xFF))
                output.append(UInt8(value >> 8))
            }
        }
        return output
    }

    /// Fundo preto e sem transparência.
    private static func context(width: Int, height: Int) -> CGContext? {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        context?.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
        context?.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context?.interpolationQuality = .high
        return context
    }
}
