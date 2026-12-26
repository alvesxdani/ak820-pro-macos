import AK820Kit
import Foundation
import SwiftUI
import Testing
@testable import AK820App

@MainActor
struct KeyColorsModelTests {
    // Arquivo temporário: os testes não podem tocar no desenho real do usuário.
    private let model = KeyColorsModel(file: SavedFile(.temporaryDirectory.appending(path: "ak820-\(UUID())/cores.json")))
    private let red = RGB(red: 255, green: 0, blue: 0)
    private let a = KeyLayout.ansi[0], b = KeyLayout.ansi[1]

    private func stroke(_ keys: Key...) {
        keys.forEach(model.paint)
        model.endStroke()
    }

    @Test func clickingAgainRemovesTheColor() {
        stroke(a)
        #expect(model.colors[a] == red)
        stroke(a)
        #expect(model.colors[a] == .black)
        model.undo()
        #expect(model.colors[a] == red)
    }

    @Test func anotherColorReplacesInsteadOfRemoving() {
        stroke(a)
        model.brush = Color(.sRGB, red: 0, green: 0, blue: 1)
        stroke(a)
        #expect(model.colors[a] == RGB(red: 0, green: 0, blue: 255))
    }

    @Test func firstKeyDecidesTheWholeStroke() {
        stroke(a)
        stroke(b, a, a)
        #expect(model.colors[a] == red && model.colors[b] == red)
        stroke(a, b, b)
        #expect(model.colors[a] == .black && model.colors[b] == .black)
    }
}
