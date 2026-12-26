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
    /// Último estado que veio do teclado ou foi gravado nele; diferente disso, há edição não aplicada.
    private var baseline: Saved?

    init(file: SavedFile<Saved> = SavedFile(named: "efeito")) {
        self.file = file
        defer { baseline = current }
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

    private var current: Saved { Saved(isOn: isOn, lighting: lighting(effect: effect)) }

    /// Ajusta a tela ao que o teclado mostra, sem atropelar uma edição ainda não aplicada.
    func sync(with lights: Lights) {
        guard status != .applying, current == baseline else { return }
        switch lights {
        case .off:
            // "Acende ao tocar" fica apagado em repouso; não dá para distinguir de desligado.
            if effect != .singleOn { isOn = false }
        case let .uniform(shown):
            isOn = true
            if effect != .static || rainbow || !shown.isDimmed(from: RGB(color)) {
                effect = .static
                rainbow = false
                color = shown.color
                brightness = Double(Lighting.levels.upperBound)
            }
        case .perKey, .moving:
            isOn = true
        }
        baseline = current
    }

    private func lighting(effect: Effect) -> Lighting {
        Lighting(effect: effect, color: RGB(color), rainbow: rainbow,
                 brightness: UInt8(brightness), speed: UInt8(speed), direction: direction)
    }

    func apply(using session: KeyboardSession) async {
        guard session.canWrite else { return }
        let sent = lighting, state = current
        status = .applying
        let result = await session.write { try $0.apply(sent) }
        // Se algo mudou durante a gravação, "Gravado" não valeria para o que está na tela.
        status = result == .applied && lighting != sent ? .idle : result
        if result == .applied {
            save(state)
            session.lights = sent.effect == .off ? .off
                : sent.effect == .static && !sent.rainbow ? .uniform(sent.color) : .moving
        }
    }

    /// Guarda só o que o teclado confirmou, para a aba reabrir com o último efeito aplicado.
    func save(_ applied: Saved) {
        baseline = applied
        do {
            try file.save(applied)
        } catch {
            status = .failed(String(localized: "Gravado no teclado, mas não foi possível salvar no Mac: \(error.localizedDescription)"))
        }
    }
}

extension RGB {
    /// Se esta cor é a outra, possivelmente mais escura por causa do brilho.
    func isDimmed(from full: RGB) -> Bool {
        let pairs = [(red, full.red), (green, full.green), (blue, full.blue)].map { (Double($0), Double($1)) }
        let peak = pairs.map(\.1).max()!
        guard peak > 0 else { return self == full }
        let scale = pairs.map(\.0).max()! / peak
        return scale <= 1.02 && pairs.allSatisfy { abs($0 - $1 * scale) <= 6 }
    }
}
