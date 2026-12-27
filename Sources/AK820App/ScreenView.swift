import AK820Kit
import SwiftUI
import UniformTypeIdentifiers

struct ScreenView: View {
    let session: KeyboardSession
    @Bindable var model: ScreenModel
    @State private var isChoosing = false
    @State private var isConfirming = false

    private var isSending: Bool { model.status == .applying }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 10) {
                ScreenPreview(model: model)
                Text(model.source == nil ? "Arraste uma imagem ou GIF para cá."
                                         : "Arraste a imagem para ajustar o corte.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .padding([.leading, .top], 24)
            controls
        }
        .disabled(isSending)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .safeAreaBar(edge: .bottom) { footer }
        .toolbar {
            ToolbarItemGroup {
                if model.isLoading { ProgressView().controlSize(.small) }
                if let official = ScreenModel.officialAnimation {
                    Button("Usar a oficial") { model.load(official) }
                        .help("Abre a animação que vem no programa oficial")
                }
                Button("Escolher arquivo…", systemImage: "photo.badge.plus") { isChoosing = true }
                    .labelStyle(.titleAndIcon)
            }
        }
        .contentShape(Rectangle())
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first, !isSending else { return false }
            model.load(url)
            return true
        }
        .fileImporter(isPresented: $isChoosing, allowedContentTypes: [.image]) { result in
            if case let .success(url) = result { model.load(url) }
        }
        .confirmationDialog("Substituir a animação do teclado?", isPresented: $isConfirming) {
            Button("Substituir") { Task { await model.send(using: session) } }
        } message: {
            Text("O app não consegue copiar a animação atual antes. O envio leva cerca de \(duration).")
        }
    }

    private var controls: some View {
        Form {
            if let source = model.source {
                Section {
                    LabeledContent("Arquivo") { Text(model.fileName).lineLimit(1).truncationMode(.middle) }
                    LabeledContent("Envio", value: summary(source))
                }
                Section {
                    Picker("Enquadramento", selection: $model.framing.fills) {
                        Text("Preencher").tag(true)
                        Text("Imagem inteira").tag(false)
                    }
                    LabeledContent("Zoom") {
                        Slider(value: $model.framing.zoom, in: 1...4).labelsHidden().accessibilityLabel("Zoom")
                    }
                }
                if source.originalFrameCount > 30 {
                    Section {
                        Picker("Máximo de quadros", selection: $model.maxFrames) {
                            ForEach([30, 60, 100, ScreenAnimation.maxFrames], id: \.self) { Text(verbatim: "\($0)").tag($0) }
                        }
                    } footer: {
                        Text("Menos quadros enviam mais rápido, com movimento menos suave.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Section {
                    Text("Escolha uma imagem ou um GIF para começar.").foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var footer: some View {
        FloatingBar {
            if isSending {
                ProgressView(value: model.progress) {
                    Text("Enviando… não tire o cabo nem feche o app.").font(.callout)
                }
                Button("Cancelar") { model.cancel() }
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
            } else {
                WriteStatusText(status: model.status,
                                idle: session.isConnected ? "Nada é gravado até você clicar em Enviar."
                                                          : "Conecte o teclado pelo cabo USB.")
                Spacer()
                Button("Enviar") { isConfirming = true }
                    .keyboardShortcut(.defaultAction)
                    .primaryAction()
                    .disabled(!session.canWrite || model.source == nil || model.isLoading)
            }
        }
    }

    private var duration: String {
        Duration.seconds(model.estimatedSeconds)
            .formatted(.units(allowed: [.minutes, .seconds], width: .wide))
    }

    private func summary(_ source: SourceImage) -> String {
        let count = source.frames.count
        let frames = count == 1 ? String(localized: "Imagem parada")
            : count == source.originalFrameCount ? String(localized: "\(count) quadros")
            : String(localized: "\(count) de \(source.originalFrameCount) quadros")
        return String(localized: "\(frames) · cerca de \(duration)")
    }
}

private struct ScreenPreview: View {
    let model: ScreenModel
    @State private var dragStart: Framing?

    private static let side = 256.0

    var body: some View {
        TimelineView(.animation(paused: (model.source?.frames.count ?? 0) < 2)) { timeline in
            Canvas { context, size in
                guard let source = model.source else { return }
                let image = frame(of: source, at: timeline.date).image
                let rect = model.framing.rect(imageWidth: Double(image.width), imageHeight: Double(image.height),
                                              side: size.width)
                context.draw(Image(decorative: image, scale: 1), in: rect)
            }
        }
        .frame(width: Self.side, height: Self.side)
        .background(.black)
        .overlay {
            if model.source == nil {
                Image(systemName: "photo.badge.plus").font(.system(size: 40)).foregroundStyle(.gray)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .contentShape(Rectangle())
        .gesture(DragGesture()
            .onChanged { drag in move(by: drag.translation) }
            .onEnded { _ in dragStart = nil })
        .accessibilityLabel("Prévia da tela")
    }

    /// Usa os mesmos limites de tempo do envio, para a prévia ter a velocidade real.
    private func frame(of source: SourceImage, at date: Date) -> SourceImage.Frame {
        func length(_ frame: SourceImage.Frame) -> Int {
            min(max(frame.milliseconds, ScreenAnimation.delays.lowerBound), ScreenAnimation.delays.upperBound)
        }
        let total = source.frames.reduce(0) { $0 + length($1) }
        var time = Int(date.timeIntervalSinceReferenceDate * 1000) % total
        for frame in source.frames {
            time -= length(frame)
            if time < 0 { return frame }
        }
        return source.frames[0]
    }

    private func move(by translation: CGSize) {
        guard let image = model.source?.frames.first?.image else { return }
        let start = dragStart ?? model.framing
        dragStart = start
        let rect = start.rect(imageWidth: Double(image.width), imageHeight: Double(image.height), side: Self.side)
        func moved(_ position: Double, _ distance: Double, _ length: Double) -> Double {
            let slack = Self.side - length
            return slack < -0.5 ? min(max(position + distance / slack, 0), 1) : position
        }
        var framing = start
        framing.x = moved(start.x, translation.width, rect.width)
        framing.y = moved(start.y, translation.height, rect.height)
        model.framing = framing
    }
}
