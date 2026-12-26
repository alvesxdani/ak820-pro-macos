import AK820Kit
import Foundation
import Observation
import SwiftUI

@MainActor @Observable
final class KeyColorsModel {
    private(set) var colors: KeyColors
    private(set) var status = WriteStatus.idle
    var brush = Color(.sRGB, red: 1, green: 0, blue: 0)
    var isErasing = false

    private var undoStack: [KeyColors] = []
    private var strokeStart: KeyColors?
    private var strokeErases = false
    private let file: SavedFile<KeyColors>

    var canUndo: Bool { !undoStack.isEmpty }

    init(file: SavedFile<KeyColors> = SavedFile(named: "cores-por-tecla")) {
        self.file = file
        colors = file.load() ?? KeyColors()
    }

    /// Pinta durante um traço; `endStroke` fecha o traço como um só passo de desfazer.
    /// Começar numa tecla que já tem a cor do pincel faz o traço inteiro apagar.
    func paint(_ key: Key) {
        if strokeStart == nil {
            strokeStart = colors
            strokeErases = isErasing || colors[key] == RGB(brush)
        }
        colors[key] = strokeErases ? .black : RGB(brush)
    }

    func endStroke() {
        guard let start = strokeStart else { return }
        strokeStart = nil
        commit(from: start)
    }

    func fill() { edit { $0.fill(RGB(brush)) } }
    func clear() { edit { $0.fill(.black) } }
    func setBrightness(_ level: UInt8) { edit { $0.brightness = level } }

    /// Traz para o desenho as cores que estão no teclado; dá para desfazer.
    func load(_ lights: Lights) {
        edit { colors in
            switch lights {
            case let .uniform(color): colors.fill(color)
            case let .perKey(shown): for key in KeyLayout.ansi { colors[key] = shown[key] }
            case .off, .moving: break
            }
        }
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        colors = previous
        changed()
    }

    func apply(using session: KeyboardSession) async {
        guard session.canWrite else { return }
        let sent = colors
        status = .applying
        let result = await session.write { try $0.apply(sent) }
        status = result == .applied && colors != sent ? .idle : result
        if result == .applied { session.lights = Lights(samples: [sent]) }
    }

    private func edit(_ change: (inout KeyColors) -> Void) {
        let before = colors
        change(&colors)
        commit(from: before)
    }

    private func commit(from before: KeyColors) {
        guard before != colors else { return }
        undoStack.append(before)
        if undoStack.count > 100 { undoStack.removeFirst() }
        changed()
    }

    private func changed() {
        if status != .applying { status = .idle }
        do {
            try file.save(colors)
        } catch {
            status = .failed(String(localized: "Não foi possível salvar o desenho no Mac: \(error.localizedDescription)"))
        }
    }
}
