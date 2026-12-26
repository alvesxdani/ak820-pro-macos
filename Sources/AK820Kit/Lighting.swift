public struct RGB: Codable, Equatable, Sendable {
    public static let black = RGB(red: 0, green: 0, blue: 0)

    public var red, green, blue: UInt8

    public init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Aceita `RRGGBB` ou `#RRGGBB`.
    public init?(hex: String) {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.utf8.count == 6, digits.allSatisfy(\.isHexDigit),
              let value = UInt32(digits, radix: 16) else { return nil }
        self.init(red: UInt8(value >> 16), green: UInt8(value >> 8 & 0xFF), blue: UInt8(value & 0xFF))
    }
}

public enum Effect: UInt8, CaseIterable, Codable, Sendable {
    case off, `static`, singleOn, singleOff, glittering, falling, colourful, breath
    case spectrum, outward, scrolling, rolling, rotating, explode, launch, ripples
    case flowing, pulsating, tilt, shuttle

    public var name: String { String(describing: self) }

    public init?(name: String) {
        guard let match = Self.allCases.first(where: { $0.name.lowercased() == name.lowercased() })
        else { return nil }
        self = match
    }

    /// Direções que o efeito aceita; vazio quando a direção não se aplica.
    public var directions: [Direction] {
        switch self {
        case .scrolling: [.up, .down]
        case .rolling, .flowing, .tilt: [.left, .right]
        default: []
        }
    }
}

public enum Direction: UInt8, Codable, Sendable {
    case left, down, up, right
}

public struct Lighting: Codable, Equatable, Sendable {
    public static let levels = UInt8(0)...UInt8(5)

    public let effect: Effect
    public let color: RGB
    public let rainbow: Bool
    public let brightness: UInt8
    public let speed: UInt8
    public let direction: Direction

    /// Brilho e velocidade acima de 5 são limitados a 5, o máximo do driver oficial.
    public init(effect: Effect, color: RGB = RGB(red: 255, green: 255, blue: 255),
                rainbow: Bool = false, brightness: UInt8 = 5, speed: UInt8 = 3,
                direction: Direction = .left) {
        self.effect = effect
        self.color = color
        self.rainbow = rainbow
        self.brightness = min(brightness, Self.levels.upperBound)
        self.speed = min(speed, Self.levels.upperBound)
        self.direction = direction
    }
}
