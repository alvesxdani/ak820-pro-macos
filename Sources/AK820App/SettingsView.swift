import AK820Kit
import SwiftUI

struct SettingsView: View {
    let session: KeyboardSession
    @State private var model = SettingsModel()

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("Relógio") {
                    HStack {
                        WriteStatusText(status: model.clockStatus, idle: "Envia a data e a hora do Mac para a tela.")
                        Spacer()
                        Button("Acertar relógio") { Task { await model.setClock(using: session) } }
                            .disabled(!session.canWrite)
                    }
                }
                Section {
                    Picker("Suspender após", selection: $model.settings.sleep) {
                        ForEach(SleepTime.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    Picker("Tempo de resposta das teclas", selection: $model.settings.responseLevel) {
                        ForEach(Array(KeyboardSettings.responseLevels), id: \.self) { level in
                            Text("\(level) (\(Self.delays[Int(level) - 1]) ms)").tag(level)
                        }
                    }
                } header: {
                    Text("Teclado")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Níveis baixos respondem mais rápido, mas podem duplicar toques. Tempos aproximados pelo cabo.")
                        if !model.isKnown {
                            Label("O teclado não informa os valores atuais; estes são os padrões do programa oficial. Aplicar grava os dois de uma vez.",
                                  systemImage: "exclamationmark.triangle")
                        }
                    }
                    .font(.callout)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)

            Divider()
            ApplyBar(session: session, status: model.status) { await model.apply(using: session) }
        }
    }

    /// Tempos informados pelo programa oficial para a conexão com fio.
    private static let delays = ["2–3", "5–6", "8–9", "13–14", "17–18"]
}

private extension SleepTime {
    var title: String {
        switch self {
        case .never: "Nunca"
        case .oneMinute: "1 minuto"
        case .fiveMinutes: "5 minutos"
        case .thirtyMinutes: "30 minutos"
        }
    }
}
