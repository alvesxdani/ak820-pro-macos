import AK820Kit
import SwiftUI

struct LightingView: View {
    let session: KeyboardSession
    @State private var model = LightingModel()

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("Iluminação") {
                    LabeledContent("No teclado agora") { currentLights }
                    Toggle("Luzes do teclado", isOn: $model.isOn)
                    if model.isOn {
                        Picker("Efeito", selection: $model.effect) {
                            ForEach(Effect.allCases.filter { $0 != .off }, id: \.self) { Text($0.title).tag($0) }
                        }
                        Toggle("Cores variadas", isOn: $model.rainbow)
                        ColorPicker("Cor", selection: $model.color, supportsOpacity: false)
                            .disabled(model.rainbow)
                        level("Brilho", value: $model.brightness)
                        if model.effect != .static {
                            level("Velocidade", value: $model.speed)
                        }
                        if !model.effect.directions.isEmpty {
                            Picker("Direção", selection: $model.direction) {
                                ForEach(model.effect.directions, id: \.self) { Text($0.title).tag($0) }
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)

            Divider()
            ApplyBar(session: session, status: model.status) { await model.apply(using: session) }
        }
        .onChange(of: session.lights, initial: true) {
            if let lights = session.lights { model.sync(with: lights) }
        }
        .onChange(of: model.lighting) {
            if model.status != .applying { model.status = .idle }
        }
    }

    @ViewBuilder private var currentLights: some View {
        switch session.lights {
        case nil: Text(session.isBusy ? "Lendo…" : "Sem leitura")
        case .off: Text("Apagado")
        case let .uniform(color):
            HStack {
                Text("Cor fixa")
                RoundedRectangle(cornerRadius: 4).fill(color.color).strokeBorder(.secondary).frame(width: 28, height: 16)
            }
        case .perKey: Text("Cor por tecla")
        case .moving: Text("Efeito em movimento")
        }
    }

    private func level(_ title: String, value: Binding<Double>) -> some View {
        LabeledContent(title) {
            HStack {
                Slider(value: value, in: 0...5, step: 1).labelsHidden().accessibilityLabel(title)
                Text("\(Int(value.wrappedValue))").monospacedDigit().frame(width: 16)
            }
            .frame(width: 220)
        }
    }
}

private extension Effect {
    var title: String {
        switch self {
        case .off: "Desligado"
        case .static: "Fixo"
        case .singleOn: "Acende ao tocar"
        case .singleOff: "Apaga ao tocar"
        case .glittering: "Cintilante"
        case .falling: "Queda"
        case .colourful: "Colorido"
        case .breath: "Respiração"
        case .spectrum: "Espectro"
        case .outward: "Para fora"
        case .scrolling: "Rolagem vertical"
        case .rolling: "Rolagem horizontal"
        case .rotating: "Rotação"
        case .explode: "Explosão"
        case .launch: "Lançamento"
        case .ripples: "Ondulações"
        case .flowing: "Fluxo"
        case .pulsating: "Pulsação"
        case .tilt: "Inclinado"
        case .shuttle: "Vaivém"
        }
    }
}

private extension Direction {
    var title: String {
        switch self {
        case .left: "Esquerda"
        case .right: "Direita"
        case .up: "Para cima"
        case .down: "Para baixo"
        }
    }
}
