import SwiftUI
import QuickLook

/// WhatsApp Web ocupando a tela, com o painel de respostas rápidas à direita da conversa.
struct WhatsAppScreen: View {
    @EnvironmentObject private var whatsapp: WhatsAppController
    @EnvironmentObject private var runner: ReplyRunner
    @AppStorage("bsl.replyPanelOpen") private var panelOpen = true

    var body: some View {
        HStack(spacing: 0) {
            ZStack(alignment: .top) {
                WebViewHost(webView: whatsapp.webView, zoom: whatsapp.zoom)
                if whatsapp.isLoading {
                    ProgressView("Abrindo o WhatsApp…")
                        .tint(Theme.red)
                        .foregroundStyle(Theme.muted)
                        .padding(.top, sz(120))
                }
                if whatsapp.isOffWhatsApp {
                    Button {
                        whatsapp.backToWhatsApp()
                    } label: {
                        Label("Voltar ao WhatsApp", systemImage: "chevron.backward")
                            .font(.system(size: sz(15), weight: .bold))
                    }
                    .buttonStyle(RedButtonStyle())
                    .shadow(color: .black.opacity(0.4), radius: 10, y: 4)
                    .padding(.top, sz(12))
                }
                if let progress = runner.progress {
                    RunProgressBanner(progress: progress)
                        .padding(.top, sz(12))
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .overlay(alignment: .trailing) {
                if !panelOpen {
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) { panelOpen = true }
                    } label: {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: sz(15), weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: sz(30), height: sz(56))
                            .background(Theme.redGradient)
                            .clipShape(UnevenRoundedCorners(radius: 10))
                            .shadow(color: .black.opacity(0.35), radius: 6, x: -2)
                    }
                    .buttonStyle(.plain)
                    .help("Mostrar respostas rápidas")
                    .keyboardShortcut("r", modifiers: [.command])
                    .transition(.move(edge: .trailing))
                }
            }

            if panelOpen {
                QuickReplyPanel {
                    withAnimation(.easeOut(duration: 0.2)) { panelOpen = false }
                }
                .frame(width: sz(330))
                .transition(.move(edge: .trailing))
            }
        }
        .animation(.easeOut(duration: 0.2), value: runner.progress)
        // PDFs e documentos abertos no WhatsApp: visualizador do iPad (botão OK fecha).
        .quickLookPreview($whatsapp.previewFile)
    }
}

/// Aba presa na borda direita (cantos arredondados só do lado esquerdo).
private struct UnevenRoundedCorners: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = min(radius, rect.height / 2, rect.width)
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + r, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.minY + r), control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - r))
        path.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.maxY), control: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct RunProgressBanner: View {
    @EnvironmentObject private var runner: ReplyRunner
    let progress: ReplyRunner.Progress

    var body: some View {
        HStack(spacing: sz(12)) {
            ProgressRing(progress: progress)
            VStack(alignment: .leading, spacing: sz(2)) {
                Text("Enviando \"\(progress.title)\"").font(.system(size: sz(14), weight: .bold))
                Text(progress.total > 1 ? "Passo \(progress.step) de \(progress.total) · \(progress.detail)" : progress.detail)
                    .font(.system(size: sz(12)))
                    .foregroundStyle(.white.opacity(0.85))
            }
            Button("Cancelar") { runner.cancel() }
                .buttonStyle(DarkButtonStyle(compact: true))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, sz(16))
        .padding(.vertical, sz(10))
        .background(Theme.redGradient)
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
    }
}

/// Anel que vai se completando conforme a resposta é enviada, com os segundos que faltam no meio.
private struct ProgressRing: View {
    let progress: ReplyRunner.Progress

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { context in
            let fraction = progress.fraction(at: context.date)
            let remaining = progress.remaining(at: context.date)
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.25), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.1), value: fraction)
                Text(remaining >= 1 ? "\(Int(remaining.rounded(.up)))s" : "…")
                    .font(.system(size: sz(11), weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }
            .frame(width: sz(38), height: sz(38))
        }
    }
}
