import AK820Kit
import Foundation
import Testing
@testable import AK820App

@MainActor
struct LightingModelTests {
    private let file = SavedFile<LightingModel.Saved>(.temporaryDirectory.appending(path: "ak820-\(UUID())/efeito.json"))

    @Test func turningOffKeepsTheChosenEffect() {
        let model = LightingModel(file: file)
        model.effect = .scrolling
        model.isOn = false
        #expect(model.lighting.effect == .off)
        model.isOn = true
        #expect(model.lighting.effect == .scrolling && model.lighting.direction == .up)
    }

    @Test func reopensWithLastApplied() {
        let applied = Lighting(effect: .tilt, color: RGB(red: 255, green: 136, blue: 0), rainbow: true,
                               brightness: 2, speed: 4, direction: .right)
        LightingModel(file: file).save(.init(isOn: false, lighting: applied))
        let reopened = LightingModel(file: file)
        #expect(!reopened.isOn && reopened.lighting.effect == .off)
        reopened.isOn = true
        #expect(reopened.lighting == applied)
    }

    @Test func followsTheKeyboard() {
        let model = LightingModel(file: file)
        model.sync(with: .off)
        #expect(!model.isOn)
        let orange = RGB(red: 255, green: 136, blue: 0)
        model.sync(with: .uniform(orange))
        #expect(model.isOn && model.lighting.effect == .static && model.lighting.color == orange)
    }

    @Test func dimmedColorKeepsBrightness() {
        let model = LightingModel(file: file)
        model.save(.init(isOn: true, lighting: Lighting(effect: .static, color: RGB(red: 0, green: 255, blue: 255))))
        let applied = LightingModel(file: file)
        applied.sync(with: .uniform(RGB(red: 0, green: 102, blue: 102)))
        #expect(applied.lighting.color == RGB(red: 0, green: 255, blue: 255))
    }

    @Test func doesNotOverwriteUnappliedEdits() {
        let model = LightingModel(file: file)
        model.effect = .ripples
        model.sync(with: .off)
        #expect(model.isOn && model.effect == .ripples)
    }
}
