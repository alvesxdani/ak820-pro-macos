/// Animação pronta para a tela de 128×128. Uma imagem parada é uma animação de um quadro.
public struct ScreenAnimation: Equatable, Sendable {
    public static let side = 128
    public static let maxFrames = 140
    public static let blockSize = 4096
    static let frameSize = side * side * 2
    static let headerSize = 256

    /// Limites que o programa oficial oferece para o tempo de cada quadro.
    public static let delays = 30...500

    public struct Frame: Equatable, Sendable {
        /// RGB565 little-endian, linha a linha a partir do topo.
        public let pixels: [UInt8]
        public let milliseconds: Int

        public init(pixels: [UInt8], milliseconds: Int) {
            precondition(pixels.count == ScreenAnimation.frameSize)
            self.pixels = pixels
            self.milliseconds = min(max(milliseconds, delays.lowerBound), delays.upperBound)
        }
    }

    public let frames: [Frame]

    public init(frames: [Frame]) {
        precondition((1...Self.maxFrames).contains(frames.count))
        self.frames = frames
    }

    public static func blockCount(frames: Int) -> Int {
        (headerSize + frames * frameSize + blockSize - 1) / blockSize
    }

    /// Cabeçalho de 256 bytes (quantidade e tempos em passos de 2 ms) e os quadros em
    /// sequência, divididos em blocos de 4096 bytes. O que sobra é preenchido com FF.
    public func blocks() -> [[UInt8]] {
        var stream = [UInt8](repeating: 0xFF, count: Self.headerSize)
        stream[0] = UInt8(frames.count)
        for (index, frame) in frames.enumerated() { stream[index + 1] = UInt8(frame.milliseconds / 2) }
        for frame in frames { stream += frame.pixels }
        let total = Self.blockCount(frames: frames.count) * Self.blockSize
        stream += [UInt8](repeating: 0xFF, count: total - stream.count)
        return stride(from: 0, to: total, by: Self.blockSize).map { Array(stream[$0 ..< $0 + Self.blockSize]) }
    }
}
