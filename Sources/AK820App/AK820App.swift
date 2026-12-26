import AppKit
import SwiftUI

@main
struct AK820App: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("AK820 Pro", id: "main") {
            MainView()
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1040, height: 640)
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

private enum Page: CaseIterable {
    case effects, keyColors, screen, settings

    var title: LocalizedStringKey {
        switch self {
        case .effects: "Efeitos"
        case .keyColors: "Cor por tecla"
        case .screen: "Tela"
        case .settings: "Ajustes"
        }
    }

    var icon: String {
        switch self {
        case .effects: "lightbulb.max"
        case .keyColors: "paintpalette"
        case .screen: "photo.on.rectangle"
        case .settings: "gearshape"
        }
    }
}

private struct MainView: View {
    // Os modelos ficam aqui para trocar de página não descartar edições nem envios em andamento.
    @State private var session = KeyboardSession()
    @State private var lighting = LightingModel()
    @State private var keyColors = KeyColorsModel()
    @State private var screen = ScreenModel()
    @State private var settings = SettingsModel()
    @State private var page = Page.effects

    var body: some View {
        ZStack {
            if session.isReady {
                content
            } else {
                LoadingView()
            }
        }
        .animation(.easeOut(duration: 0.2), value: session.isReady)
        .frame(minWidth: 1000, minHeight: 580)
        .task { await session.watchConnection() }
        .task { await session.limitLoading() }
        // As luzes podem ter mudado pelos atalhos do próprio teclado.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await session.refreshLights() }
        }
    }

    private var content: some View {
        NavigationSplitView {
            List(Page.allCases, id: \.self, selection: $page) { page in
                Label(page.title, systemImage: page.icon)
            }
            .navigationSplitViewColumnWidth(200)
            .safeAreaInset(edge: .bottom) { connection }
        } detail: {
            detail.navigationTitle(page.title)
        }
    }

    @ViewBuilder private var detail: some View {
        switch page {
        case .effects: LightingView(session: session, model: lighting)
        case .keyColors: KeyColorsView(session: session, model: keyColors)
        case .screen: ScreenView(session: session, model: screen)
        case .settings: SettingsView(session: session, model: settings)
        }
    }

    private var connection: some View {
        Label(session.isConnected ? "Conectado por USB" : "Desconectado",
              systemImage: session.isConnected ? "checkmark.circle.fill" : "cable.connector.slash")
            .foregroundStyle(session.isConnected ? .green : .secondary)
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
    }
}

private struct LoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)
            ProgressView().controlSize(.small)
            Text("Lendo o teclado…").foregroundStyle(.secondary)
        }
    }
}
