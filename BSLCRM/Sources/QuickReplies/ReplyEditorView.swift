import SwiftUI
import UniformTypeIdentifiers
import AVKit

/// Editor de uma resposta rápida (sequência de passos).
struct ReplyEditorView: View {
    @EnvironmentObject private var store: DataStore
    @Environment(\.dismiss) private var dismiss
    @State var reply: QuickReply
    @State private var pickingMediaFor: String?
    @State private var importError: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Título (ex.: Saudação, Enviar orçamento)", text: $reply.title)
                    Picker("Categoria", selection: Binding(get: { reply.categoryId ?? "" },
                                                           set: { reply.categoryId = $0.isEmpty ? nil : $0 })) {
                        Text("Sem categoria").tag("")
                        ForEach(store.data.categories) { category in
                            Text(category.name).tag(category.id)
                        }
                    }
                }

                Section {
                    ForEach($reply.steps) { $step in
                        StepEditor(step: $step, onPickMedia: { pickingMediaFor = step.id })
                    }
                    .onDelete { reply.steps.remove(atOffsets: $0) }
                    .onMove { reply.steps.move(fromOffsets: $0, toOffset: $1) }

                    Menu {
                        Section("Mensagens") {
                            addButton(.text); addButton(.audio); addButton(.image); addButton(.video)
                            addButton(.document); addButton(.contact); addButton(.pix)
                        }
                        Section("Orçamento") { addButton(.quoteImage); addButton(.quoteProposal) }
                        Section("Kanban e WhatsApp") {
                            addButton(.addToColumn); addButton(.removeFromColumn); addButton(.removeFromAllColumns)
                            addButton(.markUnread); addButton(.unpinChat)
                            addButton(.addLabel); addButton(.removeLabel); addButton(.removeAllLabels)
                        }
                        Section("Outros") { addButton(.runReply) }
                    } label: {
                        Label("Adicionar passo", systemImage: "plus.circle.fill").foregroundStyle(Theme.red)
                    }
                } header: {
                    Text("Passos (enviados em ordem)")
                } footer: {
                    Text("Variáveis no texto: #primeiroNome, #nome, #numero. Arraste para reordenar no modo Editar.")
                }
            }
            .navigationTitle(reply.title.isEmpty ? "Nova resposta" : reply.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { EditButton() }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        store.upsert(reply)
                        dismiss()
                    }
                    .bold()
                    .disabled(reply.title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .fileImporter(isPresented: Binding(get: { pickingMediaFor != nil }, set: { if !$0 { pickingMediaFor = nil } }),
                          allowedContentTypes: allowedTypes) { result in
                guard let stepId = pickingMediaFor else { return }
                pickingMediaFor = nil
                switch result {
                case .success(let url):
                    do {
                        let media = try store.importMedia(from: url)
                        if let i = reply.steps.firstIndex(where: { $0.id == stepId }) {
                            reply.steps[i].mediaFile = media.file
                            reply.steps[i].mediaMime = media.mime
                            reply.steps[i].fileName = url.lastPathComponent
                        }
                    } catch {
                        importError = error.localizedDescription
                    }
                case .failure(let error):
                    importError = error.localizedDescription
                }
            }
            .alert("Não foi possível usar o arquivo", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(importError ?? "")
            }
        }
    }

    private var allowedTypes: [UTType] {
        guard let id = pickingMediaFor, let step = reply.steps.first(where: { $0.id == id }) else { return [.item] }
        switch step.kind {
        case .audio: return [.audio]
        case .image: return [.image]
        case .video: return [.movie, .video]
        default: return [.item]
        }
    }

    private func addButton(_ kind: StepKind) -> some View {
        Button {
            var step = ReplyStep(kind: kind)
            if kind == .text { step.typingSeconds = 2 }
            reply.steps.append(step)
            if [.audio, .image, .video, .document].contains(kind) { pickingMediaFor = step.id }
        } label: {
            Label(kind.title, systemImage: kind.symbol)
        }
    }
}

private struct StepEditor: View {
    @EnvironmentObject private var store: DataStore
    @Binding var step: ReplyStep
    let onPickMedia: () -> Void
    @State private var player: AVPlayer?

    var body: some View {
        VStack(alignment: .leading, spacing: sz(10)) {
            Label(step.kind.title, systemImage: step.kind.symbol)
                .font(.system(size: sz(14), weight: .bold))
                .foregroundStyle(step.kind.sendsMessage ? Theme.red : Theme.muted)

            switch step.kind {
            case .text:
                TextField("Mensagem", text: binding(\.text), axis: .vertical)
                    .lineLimit(2...10)
            case .audio, .image, .video, .document:
                HStack {
                    Image(systemName: step.mediaFile == nil ? "exclamationmark.triangle" : "paperclip")
                    Text(step.fileName ?? (step.mediaFile == nil ? "Nenhum arquivo" : "Arquivo importado"))
                        .lineLimit(1)
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    if let file = step.mediaFile, step.kind == .audio || step.kind == .video {
                        Button {
                            if player != nil { player?.pause(); player = nil } else {
                                let p = AVPlayer(url: store.mediaFileURL(file)); p.play(); player = p
                            }
                        } label: { Image(systemName: player == nil ? "play.circle" : "stop.circle") }
                        .buttonStyle(.borderless)
                    }
                    Button(step.mediaFile == nil ? "Escolher" : "Trocar", action: onPickMedia).buttonStyle(.borderless)
                }
                if step.kind != .audio {
                    TextField("Legenda (opcional)", text: binding(\.text), axis: .vertical)
                }
            case .contact:
                TextField("Número do contato (com DDI e DDD)", text: binding(\.contactId)).keyboardType(.phonePad)
                TextField("Nome do contato", text: binding(\.contactName))
            case .pix:
                TextField("Chave Pix", text: binding(\.pixKey))
                TextField("Tipo da chave (CNPJ, CPF, e-mail…)", text: binding(\.pixKeyType))
                TextField("Nome do favorecido", text: binding(\.pixName))
            case .quoteImage:
                Text("Envia a imagem do orçamento montado agora na aba Orçamento.").font(.caption).foregroundStyle(Theme.muted)
                TextField("Legenda (opcional)", text: binding(\.text))
            case .quoteProposal:
                Text("Envia a última proposta em PDF gerada na aba Orçamento.").font(.caption).foregroundStyle(Theme.muted)
                TextField("Legenda (opcional)", text: binding(\.text))
            case .addToColumn, .removeFromColumn:
                Picker("Coluna", selection: binding(\.columnId)) {
                    Text("Escolha…").tag("")
                    ForEach(store.data.columns) { column in Text(column.name).tag(column.id) }
                }
            case .addLabel, .removeLabel:
                TextField("Id da etiqueta do WhatsApp Business", text: binding(\.labelId))
            case .runReply:
                Picker("Resposta", selection: binding(\.replyId)) {
                    Text("Escolha…").tag("")
                    ForEach(store.data.replies) { reply in Text(reply.title).tag(reply.id) }
                }
            case .removeFromAllColumns, .removeAllLabels, .markUnread, .unpinChat:
                EmptyView()
            }

            HStack(spacing: sz(16)) {
                Stepper(value: $step.waitSeconds, in: 0...600, step: 1) {
                    Text("Esperar \(Int(step.waitSeconds))s").font(.caption).foregroundStyle(Theme.muted)
                }
                if step.kind.sendsMessage {
                    Stepper(value: $step.typingSeconds, in: 0...300, step: 1) {
                        Text("\(step.kind == .audio ? "Gravando" : "Digitando") \(Int(step.typingSeconds))s")
                            .font(.caption).foregroundStyle(Theme.muted)
                    }
                }
            }
        }
        .padding(.vertical, sz(4))
        .onDisappear { player?.pause() }
    }

    private func binding(_ keyPath: WritableKeyPath<ReplyStep, String?>) -> Binding<String> {
        Binding(get: { step[keyPath: keyPath] ?? "" },
                set: { step[keyPath: keyPath] = $0.isEmpty ? nil : $0 })
    }
}
