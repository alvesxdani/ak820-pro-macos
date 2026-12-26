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

    var canWrite: Bool { isConnected && !isBusy }

    func watchConnection() async {
        while !Task.isCancelled {
            isConnected = USBTransport.isConnected()
            try? await Task.sleep(for: .seconds(2))
        }
    }

    /// Único caminho do app que grava no teclado.
    func write(_ operation: @escaping @Sendable (Keyboard) throws -> Void) async -> WriteStatus {
        isBusy = true
        defer { isBusy = false }
        // Impede o Mac de dormir ou pausar o app no meio de um envio longo.
        let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Gravando no teclado")
        defer { ProcessInfo.processInfo.endActivity(activity) }
        // A comunicação USB bloqueia, por isso roda numa thread própria.
        return await withCheckedContinuation { continuation in
            Thread.detachNewThread {
                do {
                    try operation(Keyboard(transport: USBTransport()))
                    continuation.resume(returning: .applied)
                } catch is CancellationError {
                    continuation.resume(returning: .failed("Envio cancelado."))
                } catch {
                    continuation.resume(returning: .failed("\(error)"))
                }
            }
        }
    }
}

/// Rodapé das abas: situação da gravação e botão Aplicar.
struct ApplyBar: View {
    let session: KeyboardSession
    let status: WriteStatus
    let apply: () async -> Void

    var body: some View {
        HStack {
            WriteStatusText(status: status,
                            idle: session.isConnected ? "Nada é gravado até você clicar em Aplicar."
                                                      : "Conecte o teclado pelo cabo USB.")
            Spacer()
            Button("Aplicar") { Task { await apply() } }
                .keyboardShortcut(.defaultAction)
                .disabled(!session.canWrite)
        }
        .padding()
    }
}

struct WriteStatusText: View {
    let status: WriteStatus
    let idle: String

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
