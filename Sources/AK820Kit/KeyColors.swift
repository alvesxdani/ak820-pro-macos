/// Desenho de cores por tecla. Teclas sem cor definida ficam apagadas.
public struct KeyColors: Codable, Equatable, Sendable {
    public var brightness: UInt8
    private var colors: [Int: RGB]

    public init(brightness: UInt8 = Lighting.levels.upperBound) {
        self.brightness = brightness
        colors = [:]
    }

    public subscript(key: Key) -> RGB {
        get { colors[key.led] ?? .black }
        set { colors[key.led] = newValue == .black ? nil : newValue }
    }

    public var isBlack: Bool { colors.isEmpty }

    /// A cor de todas as teclas, quando é uma só.
    public var uniformColor: RGB? {
        let first = self[KeyLayout.ansi[0]]
        return KeyLayout.ansi.allSatisfy { self[$0] == first } ? first : nil
    }

    public mutating func fill(_ color: RGB) {
        for key in KeyLayout.ansi { self[key] = color }
    }
}

/// O que as luzes estão mostrando. O teclado informa as cores, não o nome do efeito.
public enum Lights: Equatable, Sendable {
    case off
    case uniform(RGB)
    case perKey(KeyColors)
    case moving

    public init(samples: [KeyColors]) {
        guard let first = samples.first, samples.allSatisfy({ $0 == first }) else {
            self = .moving
            return
        }
        if first.isBlack {
            self = .off
        } else if let color = first.uniformColor {
            self = .uniform(color)
        } else {
            self = .perKey(first)
        }
    }
}
