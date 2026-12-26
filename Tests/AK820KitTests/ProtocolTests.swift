import Foundation
import Testing
@testable import AK820Kit

final class FakeTransport: Transport {
    var sent: [[UInt8]] = []
    var refuse: UInt8?

    func send(_ packet: [UInt8]) throws { sent.append(packet) }

    func receive() throws -> [UInt8] {
        var reply = sent.last!
        reply[3] = reply[1] == refuse ? 0xFF : 1
        return reply
    }
}

@Test func lightingPacketMatchesVendorDriver() {
    let p = Packet.lighting(Lighting(effect: .rolling, color: RGB(red: 0x12, green: 0x34, blue: 0x56),
                                     rainbow: true, brightness: 4, speed: 2, direction: .right))
    #expect(p.count == 64)
    #expect(Array(p[..<16]) == [0x0B, 0x12, 0x34, 0x56, 0, 0, 0, 0, 1, 4, 2, 3, 0, 0, 0xAA, 0x55])
    #expect(p[16...].allSatisfy { $0 == 0 })
}

@Test func offSendsNoParameters() {
    #expect(Array(Packet.lighting(Lighting(effect: .off))[..<16]) == [UInt8](repeating: 0, count: 14) + [0xAA, 0x55])
}

@Test func applyFollowsVendorSequence() throws {
    let usb = FakeTransport()
    try Keyboard(transport: usb, pause: { _ in }).apply(Lighting(effect: .static))
    #expect(usb.sent.map { [$0[0], $0[1], $0[8]] } == [
        [0x04, 0x18, 0], [0x04, 0x13, 1], [0x01, 0xFF, 0], [0x04, 0x02, 0], [0x04, 0xF0, 0],
    ])
}

@Test func refusedCommandSkipsDataAndCommitButStillFinishes() {
    let usb = FakeTransport()
    usb.refuse = 0x13
    #expect(throws: KeyboardError.self) {
        try Keyboard(transport: usb, pause: { _ in }).apply(Lighting(effect: .static))
    }
    #expect(usb.sent.map { $0[1] } == [0x18, 0x13, 0xF0])
}

@Test func parsesColors() {
    #expect(RGB(hex: "#00A0ff") == RGB(red: 0, green: 0xA0, blue: 0xFF))
    for bad in ["", "fff", "+12345", "gggggg", "#1234567"] { #expect(RGB(hex: bad) == nil) }
}

@Test func effectsAndLevels() {
    #expect(Effect(name: "SINGLEON") == .singleOn)
    #expect(Effect.shuttle.rawValue == 0x13)
    #expect(Lighting(effect: .breath, brightness: 9, speed: 200).brightness == 5)
}

@Test func layoutIsComplete() {
    #expect(KeyLayout.ansi.count == 81)
    #expect(Set(KeyLayout.ansi.map(\.led)).count == 81)
    #expect(KeyLayout.ansi.allSatisfy {
        (1...142).contains($0.led) && $0.x + $0.width <= KeyLayout.width && $0.y + Key.height <= KeyLayout.height
    })
}

@Test func keyColorBankMatchesVendorDriver() throws {
    var colors = KeyColors()
    let w = try #require(KeyLayout.ansi.first { $0.label == "W" })
    colors[w] = RGB(red: 1, green: 2, blue: 3)
    let packets = Packet.keyColors(colors)
    #expect(packets.count == 9 && packets.allSatisfy { $0.count == 64 })
    let bank = packets.flatMap { $0 }
    #expect(Array(bank[156..<160]) == [39, 1, 2, 3])
    #expect(Array(bank[..<8]) == [0, 0, 0, 0, 1, 0, 0, 0])
    #expect(Array(bank[572...]) == [0, 0, 0xAA, 0x55])
}

@Test func keyColorsUseTwoSessions() throws {
    let usb = FakeTransport()
    try Keyboard(transport: usb, pause: { _ in }).apply(KeyColors(brightness: 9))
    #expect(usb.sent.count == 18)
    #expect(usb.sent[..<7].map { $0[1] } == [0x18, 0x13, 0, 0x02, 0xF0, 0x18, 0x23])
    #expect(usb.sent[2][0] == 0x80 && usb.sent[2][9] == 5)
    #expect(usb.sent[6][8] == 9)
    #expect(usb.sent[16...].map { $0[1] } == [0x02, 0xF0])
}

@Test func keyColorsSurviveSaving() throws {
    var colors = KeyColors(brightness: 2)
    colors.fill(RGB(red: 9, green: 8, blue: 7))
    #expect(try JSONDecoder().decode(KeyColors.self, from: JSONEncoder().encode(colors)) == colors)
}
