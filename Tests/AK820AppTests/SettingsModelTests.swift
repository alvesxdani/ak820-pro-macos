import AK820Kit
import Foundation
import Testing
@testable import AK820App

@MainActor @Test func settingsReopenWithLastApplied() {
    let file = SavedFile<KeyboardSettings>(.temporaryDirectory.appending(path: "ak820-\(UUID())/ajustes.json"))
    let first = SettingsModel(file: file)
    #expect(!first.isKnown && first.settings == KeyboardSettings())
    let applied = KeyboardSettings(sleep: .never, responseLevel: 4)
    first.save(applied)
    let second = SettingsModel(file: file)
    #expect(second.isKnown && second.settings == applied)
}
