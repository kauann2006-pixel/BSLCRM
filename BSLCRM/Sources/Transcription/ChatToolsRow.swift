import SwiftUI
import UIKit

/// Linha do painel abaixo do cartão da conversa: CNPJ encontrado (consultar no Cadastro)
/// e áudios recebidos (transcrever com a OpenAI). Só aparece quando há algo.
struct ChatToolsRow: View {
    @ObservedObject private var insights = ChatInsights.shared
    @EnvironmentObject private var navigation: AppNavigation
    @EnvironmentObject private var toasts: ToastCenter
    @State private var showAudios = false

    var body: some View {
        if !insights.cnpjs.isEmpty || !insights.audios.isEmpty {
            VStack(spacing: sz(6)) {
                ForEach(insights.cnpjs, id: \.self) { cnpj in
                    HStack(spacing: sz(8)) {
                        Image(systemName: "building.columns").foregroundStyle(Theme.red)
                        Text(CNPJ.format(cnpj))
                            .font(.system(size: sz(12.5), weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Spacer(minLength: 4)
                        Button("Consultar") { consult(cnpj) }
                            .font(.system(size: sz(12), weight: .bold))
                            .buttonStyle(.plain)
                            .foregroundStyle(Theme.red)
                    }
                }
                if !insights.audios.isEmpty {
                    Button { showAudios = true } label: {
                        HStack(spacing: sz(8)) {
                            Image(systemName: "waveform").foregroundStyle(Theme.red)
                            Text("Áudios do cliente (\(insights.audios.count))")
                                .font(.system(size: sz(12.5), weight: .semibold))
                                .foregroundStyle(Theme.text)
                            Spacer(minLength: 4)
                            Text("Transcrever").font(.system(size: sz(12), weight: .bold)).foregroundStyle(Theme.red)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .popover(isPresented: $showAudios, arrowEdge: .leading) {
                        AudioTranscriptsView().frame(width: sz(380), height: sz(460))
                    }
                }
            }
            .padding(sz(10))
            .background(Theme.panelRaised.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: sz(12)))
            .padding(.horizontal, sz(10))
            .padding(.bottom, sz(8))
        }
    }

    /// Copia o CNPJ, abre a aba Cadastro e tenta preencher o campo de CNPJ da página.
    private func consult(_ cnpj: String) {
        UIPasteboard.general.string = cnpj
        let portal = PortalController.ccc
        portal.onFill = { filled in
            toasts.show(filled ? "CNPJ preenchido no Cadastro." : "CNPJ copiado: toque no campo e cole.")
        }
        navigation.section = .portal
        portal.fill(cnpj: cnpj)
    }
}

/// Lista dos áudios recebidos na conversa, com o texto de cada um.
private struct AudioTranscriptsView: View {
    @ObservedObject private var insights = ChatInsights.shared
    @ObservedObject private var transcriber = Transcriber.shared
    @EnvironmentObject private var whatsapp: WhatsAppController
    @EnvironmentObject private var toasts: ToastCenter

    var body: some View {
        VStack(alignment: .leading, spacing: sz(10)) {
            HStack {
                Text("Áudios do cliente").font(.system(size: sz(16), weight: .bold)).foregroundStyle(Theme.text)
                Spacer()
                Button("Transcrever todos") { transcribeAll() }
                    .font(.system(size: sz(13), weight: .bold))
                    .disabled(!OpenAIKey.isSet || pending.isEmpty)
            }
            if !OpenAIKey.isSet {
                Text("Coloque a chave da OpenAI em Ajustes → Transcrição de áudio.")
                    .font(.system(size: sz(12))).foregroundStyle(Theme.red)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: sz(10)) {
                    ForEach(insights.audios) { audio in row(audio) }
                }
            }
        }
        .padding(sz(16))
        .background(Theme.panel)
    }

    private var pending: [WhatsAppController.ChatMessage] {
        insights.audios.filter { transcriber.texts[$0.id] == nil }
    }

    private func row(_ audio: WhatsAppController.ChatMessage) -> some View {
        VStack(alignment: .leading, spacing: sz(6)) {
            HStack(spacing: sz(6)) {
                Image(systemName: "waveform").foregroundStyle(Theme.muted)
                Text(audio.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: sz(12), weight: .semibold)).foregroundStyle(Theme.muted)
                if audio.duration > 0 {
                    Text("· \(Int(audio.duration))s").font(.system(size: sz(12))).foregroundStyle(Theme.muted)
                }
                Spacer()
                if transcriber.working.contains(audio.id) {
                    ProgressView().controlSize(.small).tint(Theme.red)
                } else if let text = transcriber.texts[audio.id] {
                    Button { UIPasteboard.general.string = text; toasts.show("Texto copiado.") } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .buttonStyle(.plain).foregroundStyle(Theme.muted)
                } else {
                    Button("Transcrever") { transcribe(audio) }
                        .font(.system(size: sz(12), weight: .bold))
                        .buttonStyle(.plain).foregroundStyle(Theme.red)
                        .disabled(!OpenAIKey.isSet)
                }
            }
            if let text = transcriber.texts[audio.id] {
                Text(text)
                    .font(.system(size: sz(13.5)))
                    .foregroundStyle(Theme.text)
                    .textSelection(.enabled)
            }
        }
        .padding(sz(10))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panelRaised)
        .clipShape(RoundedRectangle(cornerRadius: sz(10)))
    }

    private func transcribe(_ audio: WhatsAppController.ChatMessage) {
        Task {
            do { _ = try await transcriber.transcribe(messageId: audio.id, whatsapp: whatsapp) }
            catch { toasts.show(error.localizedDescription, error: true) }
        }
    }

    private func transcribeAll() {
        let list = pending
        Task {
            for audio in list.reversed() {
                do { _ = try await transcriber.transcribe(messageId: audio.id, whatsapp: whatsapp) }
                catch { toasts.show(error.localizedDescription, error: true); return }
            }
        }
    }
}
