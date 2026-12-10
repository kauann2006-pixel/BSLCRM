import SwiftUI

/// Aba Orçamento: o Fazedor de Orçamento BSL rodando dentro do app.
struct QuoteScreen: View {
    @AppStorage("bsl.pagesZoom") private var pagesZoom = 1.0
    @EnvironmentObject private var quote: QuoteController
    @EnvironmentObject private var navigation: AppNavigation
    @EnvironmentObject private var whatsapp: WhatsAppController
    @EnvironmentObject private var runner: ReplyRunner

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: sz(12)) {
                Image(systemName: "doc.richtext.fill").foregroundStyle(Theme.red)
                VStack(alignment: .leading, spacing: sz(1)) {
                    Text("Fazedor de Orçamento").font(.system(size: sz(16), weight: .bold)).foregroundStyle(Theme.text)
                    Text(statusLine).font(.system(size: sz(12))).foregroundStyle(Theme.muted).lineLimit(1)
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
            .padding(.horizontal, sz(14))
            .padding(.vertical, sz(9))
            .frame(minHeight: sz(56))
            .background(Theme.panel)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: sz(1)) }

            WebViewHost(webView: quote.webView)
        }
        .onAppear { quote.webView.pageZoom = CGFloat(pagesZoom) }
        .onChange(of: pagesZoom) { quote.webView.pageZoom = CGFloat($0) }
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
