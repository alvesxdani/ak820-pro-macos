import AK820Kit
import Foundation
import Observation

@MainActor @Observable
final class SettingsModel {
    var settings: KeyboardSettings {
        didSet { if settings != oldValue, status != .applying { status = .idle } }
    }
    private(set) var status = WriteStatus.idle
    private(set) var clockStatus = WriteStatus.idle
    /// Falso até a primeira gravação: o teclado não informa os valores que já tem.
    private(set) var isKnown: Bool

    private let file: SavedFile<KeyboardSettings>

    init(file: SavedFile<KeyboardSettings> = SavedFile(named: "ajustes")) {
        self.file = file
        let saved = file.load()
        settings = saved ?? KeyboardSettings()
        isKnown = saved != nil
    }

    func apply(using session: KeyboardSession) async {
        guard session.canWrite else { return }
        let sent = settings
        status = .applying
        let result = await session.write { try $0.apply(sent) }
        status = result == .applied && settings != sent ? .idle : result
        if result == .applied { save(sent) }
    }

    func setClock(using session: KeyboardSession) async {
        guard session.canWrite else { return }
        clockStatus = .applying
        clockStatus = await session.write { try $0.setClock() }
    }

    /// Guarda só o que o teclado confirmou, para a aba reabrir com os valores reais.
    func save(_ applied: KeyboardSettings) {
        isKnown = true
        do {
            try file.save(applied)
        } catch {
            status = .failed(String(localized: "Gravado no teclado, mas não foi possível salvar no Mac: \(error.localizedDescription)"))
        }
    }
}
