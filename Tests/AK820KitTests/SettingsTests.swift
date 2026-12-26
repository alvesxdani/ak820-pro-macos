import Foundation
import Testing
@testable import AK820Kit

@Test func settingsPacketMatchesOfficialCapture() {
    // Captura do programa oficial com suspensão 5 min e resposta 5, exceto fn_switch (byte 5), aqui 0.
    let p = Packet.settings(KeyboardSettings(sleep: .fiveMinutes, responseLevel: 5))
    #expect(p == [0, 1, 0, 0, 0, 0, 2, 0, 5] + [UInt8](repeating: 0, count: 53) + [0xAA, 0x55])
    #expect(Packet.settings(KeyboardSettings(responseLevel: 0))[8] == 1)
    #expect(Packet.settings(KeyboardSettings(responseLevel: 99))[8] == 5)
}

@Test func clockUsesLocalTimeAndWeekday() throws {
    let zone = try #require(TimeZone(identifier: "America/Sao_Paulo"))
    // Domingo, 27/12/2026 01:30:45 UTC = sábado, 26/12 22:30:45 em São Paulo.
    let date = try #require(ISO8601DateFormatter().date(from: "2026-12-27T01:30:45Z"))
    #expect(Array(Packet.clock(date, timeZone: zone)[..<11]) == [0, 1, 0x5A, 26, 12, 26, 22, 30, 45, 0, 6])
    #expect(Packet.clock(date, timeZone: .gmt)[10] == 0)
    #expect(Array(Packet.clock(date)[62...]) == [0xAA, 0x55])
}

@Test func settingsAndClockEndAtCommit() throws {
    let usb = FakeTransport()
    let keyboard = Keyboard(transport: usb, pause: { _ in })
    try keyboard.apply(KeyboardSettings())
    #expect(usb.sent.map { $0[1] } == [0x18, 0x17, 1, 0x02])
    #expect(usb.sent[1][2] == 1 && usb.sent[1][8] == 1)
    usb.sent = []
    try keyboard.setClock()
    #expect(usb.sent.map { $0[1] } == [0x18, 0x28, 1, 0x02])
}
