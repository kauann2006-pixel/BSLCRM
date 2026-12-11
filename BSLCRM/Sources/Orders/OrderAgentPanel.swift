import SwiftUI

/// Painel do assistente (ChatGPT) na aba Pedidos: conversa, o que ele está fazendo, e a confirmação antes de enviar.
struct OrderAgentPanel: View {
    @ObservedObject private var agent = OrderAgent.shared
    @State private var draft = ""
    @FocusState private var inputFocused: Bool
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            Rectangle().fill(Theme.line).frame(height: 1)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: sz(8)) {
                        if agent.entries.isEmpty { intro }
                        ForEach(agent.entries) { entry in
                            row(entry).id(entry.id)
                        }
                        if agent.running && agent.confirmation == nil {
                            HStack(spacing: sz(8)) {
                                ProgressView().tint(Theme.red)
                                Text("Trabalhando…").font(.system(size: sz(12.5))).foregroundStyle(Theme.muted)
                            }
                            .id("working")
                        }
                    }
                    .padding(sz(12))
                }
                .onChange(of: agent.entries.count) { _ in
                    guard let last = agent.entries.last?.id else { return }
                    withAnimation(.easeOut(duration: 0.15)) {
                        proxy.scrollTo(agent.running && agent.confirmation == nil ? AnyHashable("working") : AnyHashable(last),
                                       anchor: .bottom)
                    }
                }
            }
            if let confirmation = agent.confirmation { confirmCard(confirmation) }
            Rectangle().fill(Theme.line).frame(height: 1)
            inputBar
        }
        .background(Theme.panel)
    }

    private var header: some View {
        HStack(spacing: sz(8)) {
            Image(systemName: "sparkles").foregroundStyle(Theme.red)
            VStack(alignment: .leading, spacing: sz(1)) {
                Text("Assistente · Pedidos").font(.system(size: sz(15), weight: .bold)).foregroundStyle(Theme.text)
                if agent.costUSD > 0 {
                    Text(String(format: "≈ US$ %.2f nesta conversa", agent.costUSD))
                        .font(.system(size: sz(11))).foregroundStyle(Theme.muted)
                }
            }
            Spacer()
            Button { agent.reset() } label: { Image(systemName: "square.and.pencil") }
                .disabled(agent.running || agent.entries.isEmpty)
                .help("Nova conversa")
            Button(action: onClose) { Image(systemName: "xmark") }
                .help("Fechar")
        }
        .buttonStyle(.plain)
        .font(.system(size: sz(15), weight: .semibold))
        .foregroundStyle(Theme.text)
        .padding(.horizontal, sz(14))
        .frame(height: sz(54))
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: sz(8)) {
            Text("Escreva ou dite o pedido e eu lanço no site.")
                .font(.system(size: sz(14), weight: .semibold)).foregroundStyle(Theme.text)
            Text("Ex.: “Pedido para Igreja Batista Central, painel P3.9 outdoor 3x2 m, 1 unidade, R$ 38.900, entrada de 50% no Pix e o resto na entrega, entregar dia 20.”")
                .font(.system(size: sz(12.5))).foregroundStyle(Theme.muted)
            Text("Antes de clicar no botão que grava ou envia o pedido, eu paro e peço sua confirmação.")
                .font(.system(size: sz(12.5))).foregroundStyle(Theme.muted)
            if !OpenAIKey.isSet {
                Label("Falta a chave da OpenAI: Ajustes → OpenAI (ChatGPT).", systemImage: "key.fill")
                    .font(.system(size: sz(12.5), weight: .semibold)).foregroundStyle(Theme.red)
            }
        }
        .padding(sz(12))
        .background(Theme.panelRaised.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: sz(10)))
    }

    @ViewBuilder
    private func row(_ entry: OrderAgent.Entry) -> some View {
        switch entry.kind {
        case .user:
            HStack {
                Spacer(minLength: sz(40))
                Text(entry.text)
                    .font(.system(size: sz(13.5)))
                    .foregroundStyle(.white)
                    .padding(.horizontal, sz(11)).padding(.vertical, sz(8))
                    .background(Theme.redGradient)
                    .clipShape(RoundedRectangle(cornerRadius: sz(12)))
                    .textSelection(.enabled)
            }
        case .assistant:
            Text(entry.text)
                .font(.system(size: sz(13.5)))
                .foregroundStyle(Theme.text)
                .padding(.horizontal, sz(11)).padding(.vertical, sz(8))
                .background(Theme.panelRaised)
                .clipShape(RoundedRectangle(cornerRadius: sz(12)))
                .textSelection(.enabled)
        case .action:
            Label(entry.text, systemImage: "cursorarrow.click.2")
                .font(.system(size: sz(11.5)))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
        case .info:
            Label(entry.text, systemImage: "info.circle")
                .font(.system(size: sz(12)))
                .foregroundStyle(Theme.muted)
        case .error:
            Label(entry.text, systemImage: "exclamationmark.triangle.fill")
                .font(.system(size: sz(12.5), weight: .semibold))
                .foregroundStyle(Theme.red)
        }
    }

    private func confirmCard(_ confirmation: OrderAgent.Confirmation) -> some View {
        VStack(alignment: .leading, spacing: sz(10)) {
            Label("Confirmar envio?", systemImage: "hand.raised.fill")
                .font(.system(size: sz(14), weight: .bold)).foregroundStyle(Theme.text)
            Text("O assistente quer clicar em “\(confirmation.label)”. Confira o pedido na tela antes.")
                .font(.system(size: sz(12.5))).foregroundStyle(Theme.muted)
            HStack(spacing: sz(10)) {
                Button("Não") { agent.answerConfirmation(false) }
                    .buttonStyle(DarkButtonStyle())
                Button("Confirmar") { agent.answerConfirmation(true) }
                    .buttonStyle(RedButtonStyle())
            }
        }
        .padding(sz(12))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panelRaised)
        .overlay(alignment: .top) { Rectangle().fill(Theme.red).frame(height: 2) }
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: sz(8)) {
            TextField(agent.running ? "Aguarde…" : "Descreva o pedido (pode ditar pelo teclado)", text: $draft, axis: .vertical)
                .lineLimit(1...6)
                .font(.system(size: sz(14)))
                .focused($inputFocused)
                .disabled(agent.running)
                .padding(.horizontal, sz(10)).padding(.vertical, sz(8))
                .background(Theme.panelRaised)
                .clipShape(RoundedRectangle(cornerRadius: sz(10)))
                .onSubmit(send)
            if agent.running {
                Button { agent.stop() } label: {
                    Image(systemName: "stop.fill").frame(width: sz(38), height: sz(38))
                }
                .buttonStyle(DarkButtonStyle(compact: true))
                .help("Parar")
            } else {
                Button(action: send) {
                    Image(systemName: "arrow.up").frame(width: sz(38), height: sz(38))
                }
                .buttonStyle(RedButtonStyle(compact: true))
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(sz(10))
    }

    private func send() {
        let text = draft
        draft = ""
        agent.send(text)
    }
}
