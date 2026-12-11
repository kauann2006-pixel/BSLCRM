import SwiftUI

/// "Editar e enviar" (o olho do painel): mostra os passos da resposta já com o nome do cliente.
/// Dá para mudar os textos e pular passos só neste envio; a resposta salva continua igual.
struct ReplySendPreview: View {
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var runner: ReplyRunner
    @Environment(\.dismiss) private var dismiss
    let reply: QuickReply
    let chat: ActiveChat
    /// Chamado depois de mandar (conta o uso da resposta).
    let onSent: () -> Void

    @State private var steps: [ReplyStep] = []
    @State private var skipped: Set<String> = []
    @State private var loaded = false

    private var chatName: String {
        chat.firstName.isEmpty ? (chat.name.isEmpty ? "este contato" : chat.name) : chat.firstName
    }

    private var sendingCount: Int { steps.filter { !skipped.contains($0.id) }.count }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label("Mude o que quiser só para este envio. A resposta salva continua igual.",
                          systemImage: "eye")
                        .foregroundStyle(Theme.muted)
                }
                ForEach(Array(steps.indices), id: \.self) { index in
                    stepSection(index)
                }
                Section {
                    Button(action: send) {
                        Label("Enviar para \(chatName)", systemImage: "paperplane.fill")
                            .font(.system(size: sz(15), weight: .bold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(RedButtonStyle())
                    .disabled(sendingCount == 0)
                    .listRowBackground(Color.clear)
                } footer: {
                    Text(sendingCount == steps.count ? "Todos os passos vão ser enviados."
                         : "\(sendingCount) de \(steps.count) passos vão ser enviados.")
                }
            }
            .navigationTitle(reply.title.isEmpty ? "Resposta rápida" : reply.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enviar", action: send).bold().disabled(sendingCount == 0)
                }
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        // Já com #primeiroNome, #nome e #numero trocados: você edita o texto que o cliente vai ler.
        steps = reply.steps.map { step in
            var copy = step
            if let text = step.text { copy.text = runner.fill(text, chat: chat) }
            return copy
        }
    }

    private func send() {
        var copy = reply
        copy.steps = steps.filter { !skipped.contains($0.id) }
        guard !copy.steps.isEmpty else { return }
        runner.run(copy, on: chat)
        onSent()
        dismiss()
    }

    // MARK: Passos

    @ViewBuilder
    private func stepSection(_ index: Int) -> some View {
        let step = steps[index]
        let included = !skipped.contains(step.id)
        Section {
            Toggle(isOn: Binding(get: { !skipped.contains(step.id) },
                                 set: { on in if on { skipped.remove(step.id) } else { skipped.insert(step.id) } })) {
                Label(step.kind.title, systemImage: step.kind.symbol)
                    .font(.system(size: sz(14), weight: .semibold))
            }
            .tint(Theme.red)
            Group {
                stepBody(index)
                if let timing = timing(step) {
                    Text(timing).font(.system(size: sz(12))).foregroundStyle(Theme.muted)
                }
            }
            .disabled(!included)
            .opacity(included ? 1 : 0.4)
        } header: {
            Text("Passo \(index + 1)")
        }
    }

    @ViewBuilder
    private func stepBody(_ index: Int) -> some View {
        let step = steps[index]
        switch step.kind {
        case .text:
            TextEditor(text: textBinding(index))
                .frame(minHeight: sz(90))
                .font(.system(size: sz(15)))
        case .image, .video, .document:
            fileRow(step)
            TextField("Legenda (opcional)", text: textBinding(index), axis: .vertical)
                .lineLimit(1...6)
        case .audio:
            fileRow(step)
        case .contact:
            Text([step.contactName, step.contactId].compactMap { $0 }.joined(separator: " · "))
                .foregroundStyle(Theme.text)
        case .pix:
            Text([step.pixKeyType, step.pixKey, step.pixName].compactMap { $0 }.joined(separator: " · "))
                .foregroundStyle(Theme.text)
        case .runReply:
            Text("Envia a resposta \"\(store.reply(id: step.replyId)?.title ?? "?")\"")
                .foregroundStyle(Theme.text)
        case .addToColumn, .removeFromColumn:
            Text(store.data.columns.first(where: { $0.id == step.columnId })?.name ?? "Coluna")
                .foregroundStyle(Theme.text)
        default:
            EmptyView()
        }
    }

    private func fileRow(_ step: ReplyStep) -> some View {
        HStack(spacing: sz(8)) {
            Image(systemName: step.kind.symbol).foregroundStyle(Theme.red)
            Text(step.fileName ?? step.mediaFile ?? "Arquivo")
                .lineLimit(1)
                .foregroundStyle(Theme.text)
        }
    }

    private func textBinding(_ index: Int) -> Binding<String> {
        Binding(get: { steps.indices.contains(index) ? (steps[index].text ?? "") : "" },
                set: { value in if steps.indices.contains(index) { steps[index].text = value } })
    }

    private func timing(_ step: ReplyStep) -> String? {
        var parts: [String] = []
        if step.waitSeconds > 0 { parts.append("espera \(seconds(step.waitSeconds))") }
        if step.typingSeconds > 0 {
            parts.append((step.kind == .audio ? "gravando " : "digitando ") + seconds(step.typingSeconds))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func seconds(_ value: Double) -> String {
        value == value.rounded() ? "\(Int(value)) s" : String(format: "%.1f s", value)
    }
}
