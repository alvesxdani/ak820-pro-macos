import AppKit
import SwiftUI

@main
struct AK820App: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("AK820 Pro", id: "main") {
            MainView()
        }
        .windowResizability(.contentSize)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Com `swift run` não há bundle; sem isto a janela não ganha foco nem ícone no Dock.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

private struct MainView: View {
    @State private var session = KeyboardSession()

    var body: some View {
        VStack(spacing: 0) {
            Label(session.isConnected ? "Conectado por USB" : "Desconectado",
                  systemImage: session.isConnected ? "checkmark.circle.fill" : "cable.connector.slash")
                .foregroundStyle(session.isConnected ? .green : .secondary)
                .font(.callout)
                .padding(.vertical, 10)
            TabView {
                LightingView(session: session).tabItem { Text("Efeitos") }
                KeyColorsView(session: session).tabItem { Text("Cor por tecla") }
                ScreenView(session: session).tabItem { Text("Tela") }
                SettingsView(session: session).tabItem { Text("Ajustes") }
            }
            .padding([.horizontal, .bottom])
        }
        .frame(width: 820, height: 560)
        .task { await session.watchConnection() }
    }
}
