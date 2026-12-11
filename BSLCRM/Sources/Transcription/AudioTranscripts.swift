import Combine
import Foundation

/// Mostra a transcrição embaixo de cada áudio recebido na conversa aberta do WhatsApp e, com a chave
/// da OpenAI salva, transcreve sozinho os áudios novos (um de cada vez, do mais recente para o mais antigo).
/// O texto fica guardado no iPad (Transcriber): reabrir a conversa não gasta de novo.
@MainActor
final class AudioTranscripts {
    static let shared = AudioTranscripts()
    /// Ajustes → Transcrição de áudio → "Transcrever sozinho".
    static let autoKey = "bsl.autoTranscribe"

    static var autoEnabled: Bool {
        UserDefaults.standard.object(forKey: autoKey) as? Bool ?? true
    }

    private weak var whatsapp: WhatsAppController?
    private var subscriptions: Set<AnyCancellable> = []
    private var queue: [String] = []
    private var worker: Task<Void, Never>?
    /// Áudios que falharam nesta conversa (id → motivo). Reabrir a conversa tenta de novo.
    private var failed: [String: String] = [:]

    func attach(_ whatsapp: WhatsAppController) {
        guard self.whatsapp == nil else { return }
        self.whatsapp = whatsapp
        let insights = ChatInsights.shared
        let transcriber = Transcriber.shared
        insights.$chatId
            .removeDuplicates()
            .sink { [weak self] _ in
                self?.failed = [:]
                self?.queue = []
            }
            .store(in: &subscriptions)
        insights.$audios
            .combineLatest(transcriber.$texts, transcriber.$working)
            .debounce(for: .milliseconds(150), scheduler: RunLoop.main)
            .sink { [weak self] audios, _, _ in self?.refresh(audios) }
            .store(in: &subscriptions)
        // A página do WhatsApp recarregou (perde as caixas): manda de novo.
        whatsapp.$isReady
            .removeDuplicates()
            .filter { $0 }
            .debounce(for: .seconds(1), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.refresh(ChatInsights.shared.audios) }
            .store(in: &subscriptions)
    }

    /// Chame depois de salvar/apagar a chave da OpenAI ou de ligar/desligar o automático.
    func settingsChanged() {
        failed = [:]
        refresh(ChatInsights.shared.audios)
    }

    private func refresh(_ audios: [WhatsAppController.ChatMessage]) {
        guard let whatsapp else { return }
        let texts = Transcriber.shared.texts
        let auto = Self.autoEnabled && OpenAIKey.isSet
        var items: [[String: String]] = []
        for audio in audios {
            if let text = texts[audio.id] {
                items.append(["id": audio.id, "state": "done", "text": text])
            } else if let reason = failed[audio.id] {
                items.append(["id": audio.id, "state": "error", "text": "Não deu para transcrever: \(reason)"])
            } else if auto {
                items.append(["id": audio.id, "state": "working", "text": "Transcrevendo…"])
                enqueue(audio.id)
            } else if Transcriber.shared.working.contains(audio.id) {
                items.append(["id": audio.id, "state": "working", "text": "Transcrevendo…"])
            }
        }
        Task { _ = try? await whatsapp.call("setTranscripts", ["items": items]) }
    }

    private func enqueue(_ id: String) {
        guard !queue.contains(id), !Transcriber.shared.working.contains(id) else { return }
        queue.append(id)
        guard worker == nil else { return }
        worker = Task { [weak self] in
            while true {
                guard let self, !self.queue.isEmpty else { break }
                let id = self.queue.removeFirst()
                // Saiu da conversa ou desligou: não gasta com áudio que ninguém está vendo.
                guard Self.autoEnabled, let whatsapp = self.whatsapp,
                      ChatInsights.shared.audios.contains(where: { $0.id == id }),
                      Transcriber.shared.texts[id] == nil else { continue }
                do {
                    _ = try await Transcriber.shared.transcribe(messageId: id, whatsapp: whatsapp)
                } catch {
                    self.failed[id] = error.localizedDescription
                    if let problem = error as? Transcriber.TranscribeError, problem.stopsAll {
                        for queued in self.queue { self.failed[queued] = problem.message }
                        self.queue.removeAll()
                    }
                    self.refresh(ChatInsights.shared.audios)
                }
            }
            self?.worker = nil
        }
    }
}
