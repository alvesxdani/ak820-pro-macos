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

    public mutating func fill(_ color: RGB) {
        for key in KeyLayout.ansi { self[key] = color }
    }
}
