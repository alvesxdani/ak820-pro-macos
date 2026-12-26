import Foundation

public enum SleepTime: UInt8, CaseIterable, Codable, Sendable {
    case never, oneMinute, fiveMinutes, thirtyMinutes
}

/// Ajustes gravados num bloco só: mudar um regrava todos.
/// Os valores iniciais são os padrões do driver oficial.
public struct KeyboardSettings: Codable, Equatable, Sendable {
    public static let responseLevels = UInt8(1)...UInt8(5)

    public var sleep: SleepTime
    /// Nível do filtro de repetição das teclas: 1 é o mais rápido, 5 o mais lento.
    public var responseLevel: UInt8

    public init(sleep: SleepTime = .fiveMinutes, responseLevel: UInt8 = 2) {
        self.sleep = sleep
        self.responseLevel = responseLevel
    }
}

extension Packet {
    /// Bytes 2 a 4 (bloqueios de Win, Alt+F4 e Alt+Tab) e 5 (`fn_switch`) vão em zero,
    /// o padrão do driver oficial. No teste em hardware, `fn_switch` não mudou F11/F12.
    public static func settings(_ settings: KeyboardSettings) -> [UInt8] {
        var p = [UInt8](repeating: 0, count: size)
        p[1] = 1
        p[6] = settings.sleep.rawValue
        let levels = KeyboardSettings.responseLevels
        p[8] = min(max(settings.responseLevel, levels.lowerBound), levels.upperBound)
        p[62] = 0xAA
        p[63] = 0x55
        return p
    }

    /// Data e hora no fuso indicado. O byte 10 é o dia da semana, com domingo = 0.
    public static func clock(_ date: Date, timeZone: TimeZone = .current) -> [UInt8] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second, .weekday], from: date)
        var p = [UInt8](repeating: 0, count: size)
        p[1] = 1
        p[2] = 0x5A
        p[3] = UInt8(c.year! % 100)
        p[4] = UInt8(c.month!)
        p[5] = UInt8(c.day!)
        p[6] = UInt8(c.hour!)
        p[7] = UInt8(c.minute!)
        p[8] = UInt8(c.second!)
        p[10] = UInt8(c.weekday! - 1)
        p[62] = 0xAA
        p[63] = 0x55
        return p
    }
}
