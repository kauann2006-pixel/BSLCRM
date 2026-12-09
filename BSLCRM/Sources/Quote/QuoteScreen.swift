import SwiftUI

/// Aba Orçamento: o Fazedor de Orçamento BSL rodando dentro do app.
struct QuoteScreen: View {
    @EnvironmentObject private var quote: QuoteController
    @EnvironmentObject private var navigation: AppNavigation
    @EnvironmentObject private var whatsapp: WhatsAppController
    @EnvironmentObject private var runner: ReplyRunner

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "doc.richtext.fill").foregroundStyle(Theme.red)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Fazedor de Orçamento").font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.text)
                    Text(statusLine).font(.system(size: 12)).foregroundStyle(Theme.muted).lineLimit(1)
                }
                Spacer()
                if let chat = whatsapp.activeChat {
                    Button {
                        runner.run(step: ReplyStep(kind: .quoteImage), title: "Orçamento", on: chat)
                        navigation.section = .whatsapp
                    } label: {
                        Label("Enviar para \(chat.firstName.isEmpty ? "a conversa" : chat.firstName)", systemImage: "paperplane.fill")
                    }
                    .buttonStyle(RedButtonStyle(compact: true))
                }
                Button {
                    quote.reload()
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

            WebViewHost(webView: quote.webView)
        }
    }

    private var statusLine: String {
        var parts: [String] = []
        if let image = quote.lastImage {
            parts.append("Imagem pronta (\(image.createdAt.formatted(date: .omitted, time: .shortened)))")
        }
        if let proposal = quote.lastProposal {
            parts.append("Proposta: \(proposal.fileName)")
        }
        return parts.isEmpty ? "Monte o orçamento e use \"Colar orçamento\" na conversa do WhatsApp." : parts.joined(separator: " · ")
    }
}
