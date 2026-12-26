import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import AK820Kit

private final class FakeDisplay: DisplayTransport {
    var blocks: [[UInt8]] = []
    var failsAt: Int?
    func write(_ block: [UInt8]) throws {
        if blocks.count == failsAt { throw KeyboardError.noAcknowledgement }
        blocks.append(block)
    }
}

private func frame(_ byte: UInt8, _ ms: Int) -> ScreenAnimation.Frame {
    .init(pixels: [UInt8](repeating: byte, count: 32768), milliseconds: ms)
}

/// Metade de cima vermelha e a de baixo azul; o GIF tem `delays.count` quadros iguais.
private func makeGIF(width: Int, height: Int, delays: [Double]) throws -> URL {
    let context = try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                         space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                         bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
    context.setFillColor(red: 0, green: 0, blue: 1, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
    context.fill(CGRect(x: 0, y: height / 2, width: width, height: height / 2))
    let image = try #require(context.makeImage())
    let url = URL.temporaryDirectory.appending(path: "ak820-\(UUID()).gif")
    let file = try #require(CGImageDestinationCreateWithURL(url as CFURL, "com.compuserve.gif" as CFString, delays.count, nil))
    for delay in delays {
        CGImageDestinationAddImage(file, image, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary)
    }
    #expect(CGImageDestinationFinalize(file))
    return url
}

@Test func streamMatchesVendorFormat() {
    let blocks = ScreenAnimation(frames: [frame(0x12, 100), frame(0x34, 9999), frame(0x56, 1)]).blocks()
    #expect(blocks.count == 25 && blocks.allSatisfy { $0.count == 4096 })
    let stream = blocks.flatMap { $0 }
    #expect(Array(stream[..<5]) == [3, 50, 250, 15, 0xFF])
    #expect(stream[255] == 0xFF && stream[256] == 0x12 && stream[256 + 32768] == 0x34 && stream[256 + 65536] == 0x56)
    #expect(stream[(256 + 3 * 32768)...].allSatisfy { $0 == 0xFF })
    #expect(ScreenAnimation.blockCount(frames: 1) == 9)
    #expect(ScreenAnimation.blockCount(frames: 140) == 1121)
}

@Test func uploadSequence() throws {
    let usb = FakeTransport(), display = FakeDisplay()
    var progress: [Double] = []
    let animation = ScreenAnimation(frames: (0..<40).map { _ in frame(0, 50) })
    try Keyboard(transport: usb, pause: { _ in }).upload(animation, to: display, progress: { progress.append($0) })
    #expect(usb.sent.map { $0[1] } == [0x18, 0x72, 0x02])
    #expect(usb.sent[1][2] == 1 && usb.sent[1][8] == 0x41 && usb.sent[1][9] == 1) // 321 blocos
    #expect(display.blocks == animation.blocks())
    #expect(progress.count == 321 && progress.last == 1)
}

@Test func interruptedUploadNeverCommits() {
    for cancelled in [true, false] {
        let usb = FakeTransport(), display = FakeDisplay()
        display.failsAt = 3
        #expect(throws: (any Error).self) {
            try Keyboard(transport: usb, pause: { _ in }).upload(
                ScreenAnimation(frames: [frame(0, 50)]), to: display,
                isCancelled: { cancelled && display.blocks.count == 2 })
        }
        #expect(display.blocks.count == (cancelled ? 2 : 3))
        #expect(usb.sent.map { $0[1] } == [0x18, 0x72, 0xF0])
    }
}

@Test func framingRects() {
    var framing = Framing()
    #expect(framing.rect(imageWidth: 200, imageHeight: 100, side: 100) == CGRect(x: -50, y: 0, width: 200, height: 100))
    framing.x = 1
    #expect(framing.rect(imageWidth: 200, imageHeight: 100, side: 100).minX == -100)
    framing.fills = false
    #expect(framing.rect(imageWidth: 200, imageHeight: 100, side: 100) == CGRect(x: 0, y: 25, width: 100, height: 50))
}

@Test func gifBecomesUprightRGB565() throws {
    let source = try SourceImage(contentsOf: makeGIF(width: 300, height: 300, delays: [0.05, 0.2]))
    let animation = source.render(Framing())
    #expect(animation.frames.map(\.milliseconds) == [50, 200])
    let pixels = animation.frames[0].pixels
    #expect(Array(pixels[..<2]) == [0x00, 0xF8])       // topo vermelho
    #expect(Array(pixels.suffix(2)) == [0x1F, 0x00])   // base azul
}

@Test func longGIFKeepsDuration() throws {
    let source = try SourceImage(contentsOf: makeGIF(width: 20, height: 20, delays: Array(repeating: 0.05, count: 210)), maxFrames: 70)
    #expect(source.originalFrameCount == 210 && source.frames.count == 70)
    #expect(source.frames.allSatisfy { $0.milliseconds == 150 })
}

@Test func rejectsNonImages() throws {
    let url = URL.temporaryDirectory.appending(path: "ak820-\(UUID()).txt")
    try Data("oi".utf8).write(to: url)
    #expect(throws: (any Error).self) { try SourceImage(contentsOf: url) }
}

@Test func busyStartIsRetried() throws {
    final class Busy: Transport {
        var starts = 0, last: [UInt8] = []
        func send(_ packet: [UInt8]) { last = packet; if packet[1] == 0x18 { starts += 1 } }
        func receive() -> [UInt8] {
            var reply = last
            reply[3] = last[1] == 0x18 && starts < 3 ? 0xFF : 1
            return reply
        }
    }
    let usb = Busy()
    try Keyboard(transport: usb, pause: { _ in }).setClock()
    #expect(usb.starts == 3)
}
