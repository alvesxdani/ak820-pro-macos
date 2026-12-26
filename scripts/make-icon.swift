// Desenha o ícone do app. Uso: swift scripts/make-icon.swift Packaging/AppIcon.icns
import AppKit

let iconset = URL.temporaryDirectory.appending(path: "ak820-\(UUID()).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func draw(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let transform = NSAffineTransform()
    transform.scale(by: CGFloat(pixels) / 1024)
    transform.concat()

    // Grade de ícones do macOS: corpo de 824 pt centrado em 1024.
    let body = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(starting: NSColor(white: 0.24, alpha: 1), ending: NSColor(white: 0.09, alpha: 1))!.draw(in: body, angle: -90)

    let size = 150.0, gap = 28.0, start = 512 - (size * 4 + gap * 3) / 2
    for row in 0..<4 {
        for column in 0..<4 {
            let x = start + Double(column) * (size + gap), y = start + Double(row) * (size + gap)
            // A telinha ocupa o canto superior direito.
            if row == 3 && column == 3 { continue }
            let isSpace = row == 0 && (1...2).contains(column)
            if isSpace && column == 2 { continue }
            let hue = (Double(column) + Double(3 - row)) / 7.5
            NSColor(hue: hue, saturation: 0.75, brightness: 1, alpha: 1).setFill()
            NSBezierPath(roundedRect: NSRect(x: x, y: y, width: isSpace ? size * 2 + gap : size, height: size),
                         xRadius: 34, yRadius: 34).fill()
        }
    }
    let corner = start + 3 * (size + gap)
    NSColor.black.setFill()
    NSBezierPath(roundedRect: NSRect(x: corner, y: corner, width: size, height: size), xRadius: 34, yRadius: 34).fill()
    NSColor.white.setStroke()
    let screen = NSBezierPath(roundedRect: NSRect(x: corner + 6, y: corner + 6, width: size - 12, height: size - 12),
                              xRadius: 28, yRadius: 28)
    screen.lineWidth = 12
    screen.stroke()
    return rep.representation(using: .png, properties: [:])!
}

for points in [16, 32, 128, 256, 512] {
    try draw(pixels: points).write(to: iconset.appending(path: "icon_\(points)x\(points).png"))
    try draw(pixels: points * 2).write(to: iconset.appending(path: "icon_\(points)x\(points)@2x.png"))
}
let iconutil = try Process.run(URL(filePath: "/usr/bin/iconutil"),
                               arguments: ["-c", "icns", iconset.path, "-o", CommandLine.arguments[1]])
iconutil.waitUntilExit()
exit(iconutil.terminationStatus)
