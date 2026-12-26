/// Montagem dos pacotes de 64 bytes do canal de controle (usage page 0xFF13).
/// Formato conferido no driver oficial V1.0.0.5; ver docs/PROTOCOLO.md.
public enum Packet {
    public static let size = 64

    /// Só os comandos usados aqui. Comandos de firmware ficam de fora de propósito.
    public enum Command: UInt8, Sendable {
        case commit = 0x02
        case lighting = 0x13
        case settings = 0x17
        case start = 0x18
        case keyColors = 0x23
        case clock = 0x28
        case image = 0x72
        case finish = 0xF0
        case readColors = 0xF5
    }

    public static func control(_ command: Command, subcommand: UInt8 = 0, value: UInt16 = 0) -> [UInt8] {
        var p = [UInt8](repeating: 0, count: size)
        p[0] = 0x04
        p[1] = command.rawValue
        p[2] = subcommand
        p[8] = UInt8(value & 0xFF)
        p[9] = UInt8(value >> 8)
        return p
    }

    public static func lighting(_ config: Lighting) -> [UInt8] {
        var p = [UInt8](repeating: 0, count: size)
        p[0] = config.effect.rawValue
        if config.effect != .off {
            p[1] = config.color.red
            p[2] = config.color.green
            p[3] = config.color.blue
            p[8] = config.rainbow ? 1 : 0
            p[9] = config.brightness
            p[10] = config.speed
            p[11] = config.direction.rawValue
        }
        p[14] = 0xAA
        p[15] = 0x55
        return p
    }

    /// Coloca o teclado no modo que mostra as cores por tecla.
    public static func customMode(brightness: UInt8) -> [UInt8] {
        var p = [UInt8](repeating: 0, count: size)
        p[0] = 0x80
        p[9] = min(brightness, Lighting.levels.upperBound)
        p[14] = 0xAA
        p[15] = 0x55
        return p
    }

    /// Banco de 576 bytes em 9 pacotes: `[led, R, G, B]` na posição led × 4.
    public static func keyColors(_ colors: KeyColors) -> [[UInt8]] {
        var bank = [UInt8](repeating: 0, count: 9 * size)
        for key in KeyLayout.ansi {
            let color = colors[key]
            bank.replaceSubrange(key.led * 4 ..< key.led * 4 + 4,
                                 with: [UInt8(key.led), color.red, color.green, color.blue])
        }
        bank[574] = 0xAA
        bank[575] = 0x55
        return stride(from: 0, to: bank.count, by: size).map { Array(bank[$0 ..< $0 + size]) }
    }

    /// Interpreta o banco lido do teclado. Devolve nil se algum LED vier fora de ordem,
    /// sinal de leitura incompleta.
    public static func parseColors(_ bank: [UInt8]) -> KeyColors? {
        guard bank.count == 9 * size else { return nil }
        var colors = KeyColors()
        for key in KeyLayout.ansi {
            let entry = bank[key.led * 4 ..< key.led * 4 + 4].map { $0 }
            guard entry[0] == UInt8(key.led) else { return nil }
            colors[key] = RGB(red: entry[1], green: entry[2], blue: entry[3])
        }
        return colors
    }

    public static func batteryQuery() -> [UInt8] {
        var p = [UInt8](repeating: 0, count: size)
        p[0] = 0x20
        p[1] = 0x01
        return p
    }

    /// Respostas de comando repetem `04 <comando>` e trazem status 1 no byte 3.
    public static func isAcknowledged(_ reply: [UInt8], _ command: Command) -> Bool {
        reply.count >= 4 && reply[0] == 0x04 && reply[1] == command.rawValue && reply[3] == 1
    }
}
