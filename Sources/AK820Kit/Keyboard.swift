import Foundation

public enum KeyboardError: Error, Equatable, CustomStringConvertible {
    case notFound
    case multipleFound
    case io(operation: String, code: Int32)
    case shortReply(Int)
    case refused(command: UInt8, reply: [UInt8])
    case noAcknowledgement
    case incompleteReading

    public var description: String {
        switch self {
        case .notFound:
            String(localized: "AK820 Pro não encontrado. Conecte pelo cabo USB, com a chave do teclado no modo com fio.")
        case .multipleFound:
            String(localized: "Há mais de um AK820 conectado. Deixe só um.")
        case let .io(operation, code):
            String(localized: "Falha de USB em \(operation) (0x\(String(UInt32(bitPattern: code), radix: 16))).")
        case let .shortReply(count):
            String(localized: "O teclado respondeu \(count) bytes; eram esperados \(Packet.size).")
        case let .refused(command, reply):
            String(localized: "O teclado recusou o comando 0x\(String(command, radix: 16)): \(Self.hex(reply))")
        case .incompleteReading:
            String(localized: "A leitura das luzes veio incompleta.")
        case .noAcknowledgement:
            String(localized: "A tela parou de confirmar o recebimento. Confira o cabo e envie de novo.")
        }
    }

    private static func hex(_ reply: [UInt8]) -> String {
        reply.prefix(10).map { String(format: "%02x", $0) }.joined(separator: " ")
    }
}

/// Canal de pacotes com o teclado. Separado para os testes não precisarem do hardware.
public protocol Transport {
    func send(_ packet: [UInt8]) throws
    func receive() throws -> [UInt8]
}

/// Canal de dados da tela: envia um bloco de 4096 bytes e espera a confirmação.
public protocol DisplayTransport {
    func write(_ block: [UInt8]) throws
}

public struct Keyboard {
    private let transport: any Transport
    private let pause: (Duration) -> Void

    public init(transport: any Transport,
                pause: @escaping (Duration) -> Void = { Thread.sleep(forTimeInterval: $0 / .seconds(1)) }) {
        self.transport = transport
        self.pause = pause
    }

    /// Resposta crua à consulta de bateria. O valor está no byte 3.
    public func batteryReply() throws -> [UInt8] {
        try exchange(Packet.batteryQuery())
    }

    /// Grava o efeito no teclado. Fica salvo na flash: chame só por ação explícita do usuário.
    public func apply(_ lighting: Lighting) throws {
        try transaction(.lighting, value: 1, data: [Packet.lighting(lighting)])
    }

    /// Cores que os LEDs mostram neste instante. Não grava nada; é a mesma sequência
    /// que o driver oficial repete enquanto está aberto.
    public func readColors() throws -> KeyColors {
        try perform(.readColors, value: 9)
        var bank: [UInt8] = []
        for _ in 0..<9 {
            pause(.milliseconds(3))
            bank += try transport.receive()
        }
        try perform(.commit)
        guard let colors = Packet.parseColors(bank) else { throw KeyboardError.incompleteReading }
        return colors
    }

    /// Observa os LEDs por um instante para saber se estão apagados, parados ou em movimento.
    public func readLights() throws -> Lights {
        var samples: [KeyColors] = []
        // Tudo preto pode ser só o intervalo de um efeito que pulsa, então insiste mais.
        while samples.count < (samples.allSatisfy(\.isBlack) ? 5 : 3) {
            if !samples.isEmpty { pause(.milliseconds(250)) }
            samples.append(try readColors())
            if Lights(samples: samples) == .moving { break }
        }
        return Lights(samples: samples)
    }

    /// Grava as cores por tecla e ativa o modo que as mostra. Também fica salvo na flash.
    /// São duas sessões, como no driver oficial: se a segunda falhar, o teclado
    /// fica no modo por tecla com as cores antigas.
    public func apply(_ colors: KeyColors) throws {
        try transaction(.lighting, value: 1, data: [Packet.customMode(brightness: colors.brightness)])
        let packets = Packet.keyColors(colors)
        try transaction(.keyColors, value: UInt16(packets.count), data: packets)
    }

    public func apply(_ settings: KeyboardSettings) throws {
        try transaction(.settings, subcommand: 1, value: 1, data: [Packet.settings(settings)], finishes: false)
    }

    public func setClock(to date: Date = .now) throws {
        try transaction(.clock, value: 1, data: [Packet.clock(date)], finishes: false)
    }

    /// Substitui a animação gravada na tela. Interrompido no meio, o envio pode deixar
    /// a animação incompleta; basta enviar outra. `progress` recebe a fração concluída.
    public func upload(_ animation: ScreenAnimation, to display: any DisplayTransport,
                       isCancelled: () -> Bool = { false }, progress: (Double) -> Void = { _ in }) throws {
        let blocks = animation.blocks()
        // O subcomando é a posição de destino; o layout oficial do AK820 Pro só tem a 1.
        try transaction(.image, subcommand: 1, value: UInt16(blocks.count), finishes: false) {
            for (index, block) in blocks.enumerated() {
                if isCancelled() { throw CancellationError() }
                try display.write(block)
                progress(Double(index + 1) / Double(blocks.count))
            }
        }
    }

    /// START, comando, dados, COMMIT e FINISH. O driver oficial não manda FINISH em
    /// ajustes e relógio (`finishes: false`). Após falha ele sempre vai, para o
    /// teclado não ficar preso no meio da sessão.
    private func transaction(_ command: Packet.Command, subcommand: UInt8 = 0, value: UInt16,
                             data: [[UInt8]], finishes: Bool = true) throws {
        try transaction(command, subcommand: subcommand, value: value, finishes: finishes) {
            for packet in data { _ = try exchange(packet) }
        }
    }

    private func transaction(_ command: Packet.Command, subcommand: UInt8, value: UInt16,
                             finishes: Bool, sendData: () throws -> Void) throws {
        do {
            try start()
            try perform(command, subcommand: subcommand, value: value)
            try sendData()
            try perform(.commit)
        } catch {
            _ = try? exchange(Packet.control(.finish))
            throw error
        }
        if finishes { try perform(.finish) }
    }

    /// Depois de uma sessão interrompida, o teclado recusa START por cerca de 2 s.
    private func start() throws {
        for _ in 0..<10 {
            let reply = try exchange(Packet.control(.start))
            if Packet.isAcknowledged(reply, .start) { return }
            pause(.milliseconds(300))
        }
        try perform(.start)
    }

    private func perform(_ command: Packet.Command, subcommand: UInt8 = 0, value: UInt16 = 0) throws {
        let reply = try exchange(Packet.control(command, subcommand: subcommand, value: value))
        guard Packet.isAcknowledged(reply, command) else {
            throw KeyboardError.refused(command: command.rawValue, reply: reply)
        }
    }

    private func exchange(_ packet: [UInt8]) throws -> [UInt8] {
        // 35 ms é o `cmd_delaytime` do driver oficial.
        pause(.milliseconds(35))
        try transport.send(packet)
        pause(.milliseconds(50))
        let reply = try transport.receive()
        guard reply.count == Packet.size else { throw KeyboardError.shortReply(reply.count) }
        return reply
    }
}
