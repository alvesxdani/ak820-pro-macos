import Testing
@testable import AK820Kit

/// Responde a 04 F5 com um quadro de cores por leitura; o último se repete.
private final class LEDs: Transport {
    var frames: [[UInt8]]
    var reads = 0, sent: [UInt8] = [], last: [UInt8] = [], pending = 0
    init(_ frames: [KeyColors]) {
        self.frames = frames.map { Packet.keyColors($0).flatMap { $0 } }
    }
    func send(_ packet: [UInt8]) { last = packet; sent.append(packet[1]) }
    func receive() -> [UInt8] {
        if last[1] == 0xF5, pending > 0 {
            let frame = frames[min(reads, frames.count - 1)], block = 9 - pending
            pending -= 1
            if pending == 0 { reads += 1 }
            return Array(frame[block * 64 ..< block * 64 + 64])
        }
        if last[1] == 0xF5 { pending = 9 }
        last[3] = 1
        return last
    }
    var keyboard: Keyboard { Keyboard(transport: self, pause: { _ in }) }
}

private func filled(_ color: RGB) -> KeyColors { var c = KeyColors(); c.fill(color); return c }
private let red = RGB(red: 255, green: 0, blue: 0)

@Test func readsEveryKeyWithoutWriting() throws {
    var colors = filled(red)
    colors[KeyLayout.ansi[40]] = RGB(red: 1, green: 2, blue: 3)
    let leds = LEDs([colors])
    #expect(try leds.keyboard.readColors() == colors)
    #expect(leds.sent == [0xF5, 0x02])
}

@Test func classifiesLights() throws {
    var mixed = filled(red)
    mixed[KeyLayout.ansi[3]] = .black
    #expect(try LEDs([KeyColors()]).keyboard.readLights() == .off)
    #expect(try LEDs([filled(red)]).keyboard.readLights() == .uniform(red))
    #expect(try LEDs([mixed]).keyboard.readLights() == .perKey(mixed))
    #expect(try LEDs([filled(red), mixed]).keyboard.readLights() == .moving)
    // Efeito que pulsa e começa a ser lido no intervalo escuro.
    #expect(try LEDs([KeyColors(), KeyColors(), KeyColors(), filled(red)]).keyboard.readLights() == .moving)
}

@Test func scrambledReadingIsRejected() {
    let leds = LEDs([filled(red)])
    leds.frames[0].swapAt(4, 8)
    #expect(throws: KeyboardError.incompleteReading) { try leds.keyboard.readColors() }
}
