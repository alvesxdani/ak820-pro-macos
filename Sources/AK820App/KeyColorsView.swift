import AK820Kit
import SwiftUI

struct KeyColorsView: View {
    let session: KeyboardSession
    @Bindable var model: KeyColorsModel

    var body: some View {
        VStack(spacing: 24) {
            KeyboardCanvas(model: model)
            Picker("Brilho", selection: Binding { model.colors.brightness } set: { model.setBrightness($0) }) {
                ForEach(Array(Lighting.levels), id: \.self) { Text(verbatim: "\($0)").tag($0) }
            }
            .pickerStyle(.segmented)
            .fixedSize()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaBar(edge: .bottom) {
            ApplyBar(session: session, status: model.status) { await model.apply(using: session) }
        }
        .toolbar { tools }
    }

    @ToolbarContentBuilder private var tools: some ToolbarContent {
        ToolbarItemGroup {
            Picker("Ferramenta", selection: $model.isErasing) {
                Label("Pintar", systemImage: "paintbrush.pointed").tag(false)
                Label("Apagar", systemImage: "eraser").tag(true)
            }
            .pickerStyle(.segmented)
            ColorPicker("Cor", selection: $model.brush, supportsOpacity: false)
                .labelsHidden()
                .disabled(model.isErasing)
                .help("Cor do pincel")
        }
        ToolbarSpacer(.fixed)
        ToolbarItem {
            Button("Desfazer", systemImage: "arrow.uturn.backward") { model.undo() }
                .keyboardShortcut("z")
                .disabled(!model.canUndo)
                .help("Desfazer")
        }
        ToolbarSpacer(.fixed)
        ToolbarItemGroup {
            Button("Ler do teclado") { session.lights.map(model.load) }
                .disabled(!canLoad)
                .help("Traz para o desenho as cores acesas agora no teclado")
            Button("Preencher tudo") { model.fill() }
            Button("Limpar") { model.clear() }
        }
    }
}

extension KeyColorsView {
    private var canLoad: Bool {
        switch session.lights {
        case .uniform, .perKey: true
        case .off, .moving, nil: false
        }
    }
}

private struct KeyboardCanvas: View {
    let model: KeyColorsModel
    @State private var lastPoint: CGPoint?

    private static let scale = 1.2
    private static let margin = 14.0

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(KeyLayout.ansi) { key in
                let rect = Self.rect(key)
                let rgb = model.colors[key]
                RoundedRectangle(cornerRadius: 7)
                    .fill(rgb == .black ? Color(white: 0.2) : rgb.color)
                    .strokeBorder(.white.opacity(0.15))
                    .overlay {
                        Text(verbatim: Bundle.main.localizedString(forKey: key.label, value: nil, table: nil))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(rgb.isLight ? .black : .white)
                    }
                    .frame(width: rect.width, height: rect.height)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { model.paint(key); model.endStroke() }
                    .offset(x: rect.minX, y: rect.minY)
            }
        }
        .frame(width: Double(KeyLayout.width) * Self.scale + Self.margin * 2,
               height: Double(KeyLayout.height) * Self.scale + Self.margin * 2, alignment: .topLeading)
        .background(Color(white: 0.1), in: RoundedRectangle(cornerRadius: 18))
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { drag in
                paint(from: lastPoint ?? drag.location, to: drag.location)
                lastPoint = drag.location
            }
            .onEnded { _ in
                lastPoint = nil
                model.endStroke()
            })
    }

    /// Percorre o trecho entre dois eventos para um arrasto rápido não pular teclas.
    private func paint(from start: CGPoint, to end: CGPoint) {
        let steps = max(1, Int(hypot(end.x - start.x, end.y - start.y) / 8))
        for step in 0...steps {
            let t = Double(step) / Double(steps)
            let point = CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t)
            if let key = KeyLayout.ansi.first(where: { Self.rect($0).contains(point) }) { model.paint(key) }
        }
    }

    private static func rect(_ key: Key) -> CGRect {
        CGRect(x: Double(key.x) * scale + margin, y: Double(key.y) * scale + margin,
               width: Double(key.width) * scale, height: Double(Key.height) * scale)
            .insetBy(dx: -3.5, dy: -3.5)
    }
}

private extension RGB {
    var isLight: Bool { 0.299 * Double(red) + 0.587 * Double(green) + 0.114 * Double(blue) > 140 }
}
