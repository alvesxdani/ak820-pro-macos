import AK820Kit
import Observation
import SwiftUI

enum WriteStatus: Equatable {
    case idle, applying, applied
    case failed(String)
}

/// Conexão com o teclado, compartilhada pelas abas. Uma gravação por vez.
@MainActor @Observable
final class KeyboardSession {
    private(set) var isConnected = false
    private(set) var isBusy = false
    /// Verdadeiro depois da primeira leitura, ou logo de cara se não houver teclado.
    private(set) var isReady = false

    var canWrite: Bool { isConnected && !isBusy }

    /// O que as luzes mostram no teclado; nil enquanto não houver leitura.
    var lights: Lights?

    func watchConnection() async {
        while !Task.isCancelled {
            let wasConnected = isConnected
            isConnected = USBTransport.isConnected()
            if !isConnected { lights = nil }
            if isConnected && !wasConnected { await refreshLights() }
            isReady = true
            try? await Task.sleep(for: .seconds(2))
        }
    }

    /// Se o teclado não responder, a tela de carregamento não pode prender o app.
    func limitLoading() async {
        try? await Task.sleep(for: .seconds(6))
        isReady = true
    }

    /// Lê as luzes do teclado, sem gravar nada.
    func refreshLights() async {
        guard canWrite else { return }
        lights = try? await perform { try $0.readLights() }.get()
    }

    /// Único caminho do app que grava no teclado.
    func write(_ operation: @escaping @Sendable (Keyboard) throws -> Void) async -> WriteStatus {
        switch await perform(operation) {
        case .success: .applied
        case let .failure(error) where error is CancellationError: .failed(String(localized: "Envio cancelado."))
        case let .failure(error): .failed("\(error)")
        }
    }

    private func perform<Value: Sendable>(
        _ operation: @escaping @Sendable (Keyboard) throws -> Value
    ) async -> Result<Value, any Error> {
        isBusy = true
        defer { isBusy = false }
        // Impede o Mac de dormir ou pausar o app no meio de um envio longo.
        let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Falando com o teclado")
        defer { ProcessInfo.processInfo.endActivity(activity) }
        // A comunicação USB bloqueia, por isso roda numa thread própria.
        return await withCheckedContinuation { continuation in
            Thread.detachNewThread {
                continuation.resume(returning: Result { try operation(Keyboard(transport: USBTransport())) })
            }
        }
    }
}

/// Barra de vidro flutuante no rodapé das páginas; o conteúdo rola por baixo dela.
struct FloatingBar<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 12) { content }
            .padding(.leading, 18)
            .padding([.vertical, .trailing], 8)
            .frame(minHeight: 48)
            .glassEffect(.regular, in: .capsule)
            .frame(maxWidth: 560)
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
    }
}

extension View {
    /// Botão principal da barra. Preenchido em vez de vidro: vidro sobre vidro perde o contraste.
    func primaryAction() -> some View {
        buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
    }
}

/// Situação da gravação e botão Aplicar.
struct ApplyBar: View {
    let session: KeyboardSession
    let status: WriteStatus
    let apply: () async -> Void

    var body: some View {
        FloatingBar {
            WriteStatusText(status: status,
                            idle: session.isConnected ? "Nada é gravado até você clicar em Aplicar."
                                                      : "Conecte o teclado pelo cabo USB.")
            Spacer()
            Button("Aplicar") { Task { await apply() } }
                .keyboardShortcut(.defaultAction)
                .primaryAction()
                .disabled(!session.canWrite)
        }
    }
}

struct WriteStatusText: View {
    let status: WriteStatus
    let idle: LocalizedStringKey

    var body: some View {
        message.font(.callout).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var message: some View {
        switch status {
        case .idle:
            Text(idle).foregroundStyle(.secondary)
        case .applying: Text("Gravando…").foregroundStyle(.secondary)
        case .applied: Text("Gravado no teclado.").foregroundStyle(.green)
        case let .failed(message): Text(message).foregroundStyle(.red)
        }
    }
}

extension RGB {
    init(_ color: Color) {
        let c = NSColor(color).usingColorSpace(.sRGB) ?? .white
        func byte(_ v: CGFloat) -> UInt8 { UInt8((min(max(v, 0), 1) * 255).rounded()) }
        self.init(red: byte(c.redComponent), green: byte(c.greenComponent), blue: byte(c.blueComponent))
    }

    var color: Color {
        Color(.sRGB, red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255)
    }
}
