import AK820Kit
import Foundation
import Observation
import os

@MainActor @Observable
final class ScreenModel {
    /// O GIF é da AJAZZ, por isso o `.app` do DMG não o traz (nil). Com `swift run`, vem do pacote do
    /// SwiftPM; dentro de um `.app` esse pacote não existe e consultá-lo derrubaria o app.
    static let officialAnimation = (Bundle.main.bundleURL.pathExtension == "app" ? Bundle.main : .module)
        .url(forResource: "oficial", withExtension: "gif")

    private(set) var source: SourceImage?
    private(set) var fileName = ""
    private(set) var isLoading = false
    private(set) var status = WriteStatus.idle
    private(set) var progress = 0.0

    var framing = Framing() {
        didSet { if framing != oldValue, status != .applying { status = .idle } }
    }
    var maxFrames = ScreenAnimation.maxFrames {
        didSet { if maxFrames != oldValue, let url { load(url, keepsFraming: true) } }
    }

    private var url: URL?
    private var loadID = 0
    private let cancelled = OSAllocatedUnfairLock(initialState: false)

    /// Estimativa com base nos ~0,16 s por bloco medidos pelo ak820pro-modder.
    var estimatedSeconds: Int {
        Int((Double(ScreenAnimation.blockCount(frames: source?.frames.count ?? 1)) * 0.16).rounded(.up))
    }

    func load(_ url: URL, keepsFraming: Bool = false) {
        guard status != .applying else { return }
        loadID += 1
        let id = loadID, limit = maxFrames
        isLoading = true
        status = .idle
        Task {
            let result = await Task.detached {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                return Result { try SourceImage(contentsOf: url, maxFrames: limit) }
            }.value
            guard id == loadID else { return } // outro arquivo foi escolhido enquanto este abria
            isLoading = false
            switch result {
            case let .success(image):
                self.url = url
                source = image
                fileName = url == Self.officialAnimation ? String(localized: "Animação do programa oficial") : url.lastPathComponent
                if !keepsFraming { framing = Framing() }
            case let .failure(error):
                status = .failed("\(error)")
            }
        }
    }

    func send(using session: KeyboardSession) async {
        guard session.canWrite, let source else { return }
        let framing = framing, cancelled = cancelled
        cancelled.withLock { $0 = false }
        progress = 0
        status = .applying
        let result = await session.write { keyboard in
            try keyboard.upload(source.render(framing), to: USBDisplayTransport(),
                                isCancelled: { cancelled.withLock { $0 } },
                                progress: { value in Task { @MainActor in self.progress = max(self.progress, value) } })
        }
        if case let .failed(message) = result {
            status = .failed(String(localized: "\(message) A animação do teclado pode ter ficado incompleta; se for o caso, envie outra."))
        } else {
            status = result
        }
    }

    func cancel() { cancelled.withLock { $0 = true } }
}
