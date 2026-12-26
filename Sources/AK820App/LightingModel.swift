import AK820Kit
import Observation
import SwiftUI

@MainActor @Observable
final class LightingModel {
    /// Desligar preserva o efeito escolhido para quando religar.
    var isOn = true
    var effect = Effect.static {
        didSet {
            if let first = effect.directions.first, !effect.directions.contains(direction) { direction = first }
        }
    }
    var color = Color(.sRGB, red: 0, green: 1, blue: 1)
    var rainbow = false
    var brightness = 5.0
    var speed = 3.0
    var direction = Direction.left
    var status = WriteStatus.idle

    struct Saved: Codable, Equatable {
        var isOn: Bool
        var lighting: Lighting
    }

    private let file: SavedFile<Saved>

    init(file: SavedFile<Saved> = SavedFile(named: "efeito")) {
        self.file = file
        guard let saved = file.load() else { return }
        isOn = saved.isOn
        effect = saved.lighting.effect
        color = saved.lighting.color.color
        rainbow = saved.lighting.rainbow
        brightness = Double(saved.lighting.brightness)
        speed = Double(saved.lighting.speed)
        direction = saved.lighting.direction
    }

    var lighting: Lighting { lighting(effect: isOn ? effect : .off) }

    private func lighting(effect: Effect) -> Lighting {
        Lighting(effect: effect, color: RGB(color), rainbow: rainbow,
                 brightness: UInt8(brightness), speed: UInt8(speed), direction: direction)
    }

    func apply(using session: KeyboardSession) async {
        guard session.canWrite else { return }
        let sent = lighting, state = Saved(isOn: isOn, lighting: lighting(effect: effect))
        status = .applying
        let result = await session.write { try $0.apply(sent) }
        // Se algo mudou durante a gravação, "Gravado" não valeria para o que está na tela.
        status = result == .applied && lighting != sent ? .idle : result
        if result == .applied { save(state) }
    }

    /// Guarda só o que o teclado confirmou, para a aba reabrir com o último efeito aplicado.
    func save(_ applied: Saved) {
        do {
            try file.save(applied)
        } catch {
            status = .failed("Gravado no teclado, mas não foi possível salvar no Mac: \(error.localizedDescription)")
        }
    }
}
