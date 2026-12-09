import SwiftUI

/// WhatsApp Web + barra BSL CRM (Kanban, anotação, respostas rápidas, colar orçamento).
struct WhatsAppScreen: View {
    @EnvironmentObject private var whatsapp: WhatsAppController
    @EnvironmentObject private var runner: ReplyRunner

    var body: some View {
        VStack(spacing: 0) {
            ChatToolbar()
            ZStack(alignment: .top) {
                WebViewHost(webView: whatsapp.webView)
                if whatsapp.isLoading {
                    ProgressView("Abrindo o WhatsApp…")
                        .tint(Theme.red)
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 120)
                }
                if let progress = runner.progress {
                    RunProgressBanner(progress: progress)
                        .padding(.top, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.2), value: runner.progress)
        }
    }
}

private struct ChatToolbar: View {
    @EnvironmentObject private var whatsapp: WhatsAppController
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var quote: QuoteController
    @EnvironmentObject private var runner: ReplyRunner
    @EnvironmentObject private var navigation: AppNavigation
    @EnvironmentObject private var toasts: ToastCenter
    @State private var showReplies = false
    @State private var showNote = false

    var body: some View {
        HStack(spacing: 10) {
            if let chat = whatsapp.activeChat {
                chatTitle(chat)
                ColumnChips(chat: chat)
                Spacer(minLength: 8)
                noteButton(chat)
                quoteMenu(chat)
                Button {
                    showReplies = true
                } label: {
                    Label("Respostas", systemImage: "bolt.fill")
                }
                .buttonStyle(RedButtonStyle(compact: true))
                .keyboardShortcut("r", modifiers: [.command])
                .popover(isPresented: $showReplies, arrowEdge: .top) {
                    ReplyPickerView(chat: chat) { showReplies = false }
                        .frame(width: 440, height: 560)
                }
            } else {
                Image(systemName: whatsapp.isAuthenticated ? "hand.point.up.left" : "qrcode.viewfinder")
                    .foregroundStyle(Theme.red)
                Text(whatsapp.isAuthenticated
                     ? "Abra uma conversa para usar Kanban, respostas rápidas e orçamento."
                     : "Conecte: no celular, WhatsApp → Aparelhos conectados → Conectar aparelho, e leia o QR code.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                Spacer()
            }
            Button {
                whatsapp.reload()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(DarkButtonStyle(compact: true))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .frame(minHeight: 56)
        .background(Theme.panel)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
    }

    private func chatTitle(_ chat: ActiveChat) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(chat.name.isEmpty ? "Conversa" : chat.name)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
            if let phone = chat.phone {
                Text("+" + ChatKey.normalize(phone))
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: 220, alignment: .leading)
    }

    private func noteButton(_ chat: ActiveChat) -> some View {
        let hasNote = store.note(forKeys: chat.keys) != nil
        return Button {
            showNote = true
        } label: {
            Image(systemName: hasNote ? "note.text" : "square.and.pencil")
                .foregroundStyle(hasNote ? Theme.red : Theme.text)
        }
        .buttonStyle(DarkButtonStyle(compact: true))
        .popover(isPresented: $showNote, arrowEdge: .top) {
            NoteEditor(chat: chat).frame(width: 380, height: 300)
        }
    }

    private func quoteMenu(_ chat: ActiveChat) -> some View {
        Menu {
            Button {
                var step = ReplyStep(kind: .quoteImage)
                step.text = nil
                runner.run(step: step, title: "Orçamento", on: chat)
            } label: {
                Label("Imagem do orçamento atual", systemImage: "doc.richtext")
            }
            if let proposal = quote.lastProposal {
                Button {
                    runner.run(step: ReplyStep(kind: .quoteProposal), title: "Proposta em PDF", on: chat)
                } label: {
                    Label("Proposta em PDF · \(proposal.fileName)", systemImage: "doc.text.fill")
                }
            } else {
                Text("Proposta em PDF: gere na aba Orçamento")
            }
            Divider()
            Button {
                navigation.section = .quote
            } label: {
                Label("Abrir aba Orçamento", systemImage: "arrow.right.circle")
            }
        } label: {
            Label("Colar orçamento", systemImage: "doc.on.clipboard.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Theme.panelRaised)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.red.opacity(0.7)))
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }
}

/// Colunas do Kanban em que a conversa está + menu para mover.
private struct ColumnChips: View {
    @EnvironmentObject private var store: DataStore
    let chat: ActiveChat

    var body: some View {
        let current = store.columns(for: chat)
        Menu {
            Section("Mover para") {
                ForEach(store.data.columns) { column in
                    Button {
                        store.add(chat: chat, toColumn: column.id, exclusive: true)
                    } label: {
                        if current.contains(where: { $0.id == column.id }) {
                            Label(column.name, systemImage: "checkmark")
                        } else {
                            Text(column.name)
                        }
                    }
                }
            }
            if !current.isEmpty {
                Section("Também em") {
                    ForEach(store.data.columns.filter { c in !current.contains(where: { $0.id == c.id }) }) { column in
                        Button("+ \(column.name)") { store.add(chat: chat, toColumn: column.id) }
                    }
                }
                Button(role: .destructive) {
                    store.remove(chat: chat, fromColumn: nil)
                } label: {
                    Label("Tirar do Kanban", systemImage: "trash")
                }
            }
        } label: {
            HStack(spacing: 6) {
                if current.isEmpty {
                    Image(systemName: "plus.rectangle.on.rectangle")
                    Text("Kanban")
                } else {
                    ForEach(current.prefix(2)) { column in
                        HStack(spacing: 5) {
                            ColorDot(hex: column.colorHex, size: 8)
                            Text(column.name).lineLimit(1)
                        }
                    }
                    if current.count > 2 { Text("+\(current.count - 2)") }
                }
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Theme.panelRaised)
            .clipShape(Capsule())
        }
    }
}

private struct NoteEditor: View {
    @EnvironmentObject private var store: DataStore
    let chat: ActiveChat
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Anotação · \(chat.name)").font(.headline).foregroundStyle(Theme.text)
            TextEditor(text: $text)
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(Theme.panelRaised)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            Text("Salvo automaticamente, só neste iPad.").font(.caption).foregroundStyle(Theme.muted)
        }
        .padding(16)
        .background(Theme.panel)
        .onAppear { text = store.note(forKeys: chat.keys)?.text ?? "" }
        .onChange(of: text) { value in store.setNote(value, for: chat) }
    }
}

private struct RunProgressBanner: View {
    @EnvironmentObject private var runner: ReplyRunner
    let progress: ReplyRunner.Progress

    var body: some View {
        HStack(spacing: 12) {
            ProgressView().tint(.white)
            VStack(alignment: .leading, spacing: 2) {
                Text("Enviando \"\(progress.title)\"").font(.system(size: 14, weight: .bold))
                Text(progress.total > 1 ? "Passo \(progress.step) de \(progress.total) · \(progress.detail)" : progress.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.85))
            }
            Button("Cancelar") { runner.cancel() }
                .buttonStyle(DarkButtonStyle(compact: true))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.redGradient)
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
    }
}
