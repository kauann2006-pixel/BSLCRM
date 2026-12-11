import Foundation
import SwiftUI

/// Executa respostas rápidas (sequências de passos). Conversas diferentes enviam ao mesmo tempo;
/// na mesma conversa os envios entram em fila.
@MainActor
final class ReplyRunner: ObservableObject {
    static let shared = ReplyRunner()

    struct Progress: Equatable {
        var title: String
        var step: Int
        var total: Int
        var detail: String
        /// Tempo estimado de cada passo (espera + digitando + envio), em segundos.
        var estimates: [Double] = []
        /// Quando o passo atual começou.
        var stepStartedAt = Date()

        private var totalEstimate: Double { max(estimates.reduce(0, +), 0.1) }

        /// Segundos já "cumpridos": passos terminados + tempo no passo atual
        /// (nunca passa de 95% do passo, para o anel não completar antes de enviar).
        private func doneSeconds(at date: Date) -> Double {
            guard !estimates.isEmpty else { return 0 }
            let index = min(max(step - 1, 0), estimates.count - 1)
            let finished = estimates.prefix(index).reduce(0, +)
            let inStep = min(max(date.timeIntervalSince(stepStartedAt), 0), estimates[index] * 0.95)
            return finished + inStep
        }

        /// Fração concluída (0…1) para o anel de progresso.
        func fraction(at date: Date) -> Double {
            guard !estimates.isEmpty else { return 0 }
            return min(doneSeconds(at: date) / totalEstimate, 0.99)
        }

        /// Segundos que faltam (estimativa).
        func remaining(at date: Date) -> Double {
            guard !estimates.isEmpty else { return 0 }
            return max(totalEstimate - doneSeconds(at: date), 0)
        }
    }

    struct RunError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Um envio em andamento (uma resposta para uma conversa).
    struct Job: Identifiable, Equatable {
        let id: UUID
        let chatKey: String
        let chatName: String
        var progress: Progress
        /// Esperando terminar o envio anterior para a mesma conversa.
        var waiting: Bool
    }

    /// Envios em andamento, em conversas diferentes ao mesmo tempo.
    /// Na mesma conversa eles entram em fila (um termina, o outro começa).
    @Published private(set) var jobs: [Job] = []

    private weak var whatsapp: WhatsAppController?
    private weak var store: DataStore?
    private weak var quote: QuoteController?
    private weak var toasts: ToastCenter?
    private var tasks: [UUID: Task<Void, Never>] = [:]
    /// Último envio de cada conversa (o próximo espera por ele).
    private var tailByChat: [String: Task<Void, Never>] = [:]
    /// A imagem do orçamento sai de uma página só: um de cada vez.
    private var quoteTail: Task<Void, Never>?

    func configure(whatsapp: WhatsAppController, store: DataStore, quote: QuoteController, toasts: ToastCenter) {
        self.whatsapp = whatsapp
        self.store = store
        self.quote = quote
        self.toasts = toasts
    }

    var isRunning: Bool { !jobs.isEmpty }

    func cancel(_ id: UUID) {
        tasks[id]?.cancel()
        tasks[id] = nil
        if let job = jobs.first(where: { $0.id == id }) {
            toasts?.show("Envio de \"\(job.progress.title)\" para \(job.chatName) cancelado.")
        }
        jobs.removeAll { $0.id == id }
    }

    func run(_ reply: QuickReply, on chat: ActiveChat) {
        start(title: reply.title, chat: chat, onSuccess: {
            EventLog.shared.record(.reply, chat: chat, title: reply.title)
        }) { runner, job in
            try await runner.execute(reply: reply, chat: chat, depth: 0, job: job)
        }
    }

    /// Envia um único passo (usado pelo botão "Colar orçamento").
    func run(step: ReplyStep, title: String, on chat: ActiveChat) {
        start(title: title, chat: chat) { runner, job in
            runner.update(job) {
                $0 = Progress(title: title, step: 1, total: 1, detail: step.kind.title, estimates: [runner.estimate(step)])
            }
            try await runner.execute(step: step, chat: chat, depth: 0, job: job)
        }
    }

    /// Envia um arquivo do iPad (aba Vídeos) para a conversa aberta.
    func sendLocalFile(_ url: URL, mime: String, isVideo: Bool, title: String, on chat: ActiveChat) {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        start(title: title, chat: chat, onSuccess: { EventLog.shared.record(.video, chat: chat, title: title) }) { runner, job in
            runner.update(job) {
                $0 = Progress(title: title, step: 1, total: 1, detail: isVideo ? "Vídeo" : "Imagem",
                              estimates: [2 + Double(size) / 1_000_000])
            }
            guard let whatsapp = runner.whatsapp else { throw RunError(message: "WhatsApp indisponível.") }
            let data = try Data(contentsOf: url, options: .mappedIfSafe)
            try Task.checkCancellation()
            try await whatsapp.sendFile(chatId: chat.id, data: data, mime: mime, kind: isVideo ? "video" : "image",
                                        filename: url.lastPathComponent)
        }
    }

    private func update(_ id: UUID, _ change: (inout Progress) -> Void) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        change(&jobs[index].progress)
    }

    private func start(title: String, chat: ActiveChat, onSuccess: (() -> Void)? = nil,
                       _ body: @escaping (ReplyRunner, UUID) async throws -> Void) {
        let id = UUID()
        let key = chat.keys.first ?? chat.storageId
        let name = chat.firstName.isEmpty ? (chat.name.isEmpty ? "este contato" : chat.name) : chat.firstName
        let previous = tailByChat[key]
        jobs.append(Job(id: id, chatKey: key, chatName: name,
                        progress: Progress(title: title, step: 0, total: 1,
                                           detail: previous == nil ? "Preparando…" : "Na fila desta conversa…"),
                        waiting: previous != nil))
        let task = Task { [weak self] in
            // Mesma conversa: espera o envio anterior terminar (as mensagens não se misturam).
            _ = await previous?.value
            guard let self else { return }
            if let index = self.jobs.firstIndex(where: { $0.id == id }) {
                self.jobs[index].waiting = false
                self.jobs[index].progress.detail = "Preparando…"
                self.jobs[index].progress.stepStartedAt = Date()
            }
            do {
                try Task.checkCancellation()
                try await body(self, id)
                if !Task.isCancelled {
                    self.toasts?.show("\"\(title)\" enviado para \(name).")
                    onSuccess?()
                }
            } catch is CancellationError {
            } catch {
                if !Task.isCancelled { self.toasts?.show("\(name): \(error.localizedDescription)", error: true) }
            }
            self.jobs.removeAll { $0.id == id }
            self.tasks[id] = nil
        }
        tasks[id] = task
        tailByChat[key] = task
        // Limpa a "cauda" da conversa quando o último envio dela acaba.
        Task { [weak self] in
            await task.value
            if let self, self.tailByChat[key] == task { self.tailByChat[key] = nil }
        }
    }

    /// Roda a geração da imagem do orçamento uma de cada vez (é uma página só).
    private func serialQuote<T>(_ operation: @escaping () async throws -> T) async throws -> T {
        let previous = quoteTail
        let task = Task { @MainActor () async throws -> T in
            _ = await previous?.value
            return try await operation()
        }
        quoteTail = Task { _ = try? await task.value }
        return try await task.value
    }

    // MARK: - Execução

    private func execute(reply: QuickReply, chat: ActiveChat, depth: Int, job: UUID) async throws {
        guard depth < 4 else { return }
        for (index, step) in reply.steps.enumerated() {
            try Task.checkCancellation()
            if depth == 0 {
                let estimates = reply.steps.map { estimate($0) }
                update(job) { progress in
                    progress = Progress(title: reply.title, step: index + 1, total: reply.steps.count,
                                        detail: step.kind.title, estimates: estimates)
                }
            }
            try await execute(step: step, chat: chat, depth: depth, job: job)
        }
    }

    /// Estimativa de duração de um passo, para o anel de progresso.
    func estimate(_ step: ReplyStep, depth: Int = 0) -> Double {
        var seconds = max(step.waitSeconds, 0) + max(step.typingSeconds, 0)
        switch step.kind {
        case .text, .pix, .contact:
            seconds += 0.8
        case .audio, .image, .video, .document:
            let size = step.mediaFile.flatMap { file in
                try? store?.mediaFileURL(file).resourceValues(forKeys: [.fileSizeKey]).fileSize
            } ?? 0
            seconds += 1.5 + Double(size) / 1_500_000
        case .quoteImage:
            seconds += 4
        case .quoteProposal:
            seconds += 2.5
        case .runReply:
            if depth < 4, let reply = store?.reply(id: step.replyId) {
                seconds += reply.steps.reduce(0) { $0 + estimate($1, depth: depth + 1) }
            }
        default:
            seconds += 0.4
        }
        return seconds
    }

    private func pause(_ seconds: Double) async throws {
        guard seconds > 0 else { return }
        try await Task.sleep(nanoseconds: UInt64(min(seconds, 600) * 1_000_000_000))
    }

    private func execute(step: ReplyStep, chat: ActiveChat, depth: Int, job: UUID) async throws {
        guard let whatsapp, let store else { throw RunError(message: "WhatsApp indisponível.") }
        try await pause(step.waitSeconds)
        try Task.checkCancellation()
        let chatId = chat.id
        let text = step.text.map { fill($0, chat: chat) }

        switch step.kind {
        case .text:
            guard let text, !text.isEmpty else { return }
            try await whatsapp.sendText(chatId: chatId, text: text, typingSeconds: step.typingSeconds)

        case .audio:
            guard let file = step.mediaFile,
                  FileManager.default.fileExists(atPath: store.mediaFileURL(file).path) else {
                throw RunError(message: "Arquivo de mídia não encontrado nesta resposta.")
            }
            let mime = step.mediaMime ?? DataStore.mime(forExtension: (file as NSString).pathExtension.lowercased())
            // Voz do WhatsApp é OGG/Opus: MP3/M4A são convertidos aqui (a 1ª vez; depois fica guardado).
            update(job) { $0.detail = "Preparando o áudio…" }
            let voice = try await VoiceNote.prepare(fileURL: store.mediaFileURL(file), mime: mime)
            try Task.checkCancellation()
            update(job) { $0.detail = step.kind.title }
            try await whatsapp.sendFile(chatId: chatId, data: voice.data, mime: voice.mime, kind: "audio",
                                        caption: text, filename: voice.isPtt ? nil : step.fileName,
                                        typingSeconds: step.typingSeconds, ptt: voice.isPtt,
                                        waveform: (voice.duration ?? .infinity) <= VoiceNote.waveformLimit)

        case .image, .video, .document:
            guard let file = step.mediaFile,
                  let data = try? Data(contentsOf: store.mediaFileURL(file), options: .mappedIfSafe) else {
                throw RunError(message: "Arquivo de mídia não encontrado nesta resposta.")
            }
            let mime = step.mediaMime ?? DataStore.mime(forExtension: (file as NSString).pathExtension.lowercased())
            let kind: String
            switch step.kind {
            case .image: kind = "image"
            case .video: kind = "video"
            default: kind = "document"
            }
            try await whatsapp.sendFile(chatId: chatId, data: data, mime: mime, kind: kind, caption: text,
                                        filename: step.fileName ?? (step.kind == .document ? file : nil),
                                        typingSeconds: step.typingSeconds)

        case .contact:
            guard let contact = step.contactId else { return }
            try await whatsapp.sendContact(chatId: chatId, contactId: contact, name: step.contactName)

        case .pix:
            var lines = ["*Chave Pix*" + (step.pixKeyType.map { " (\($0))" } ?? "") + ":", step.pixKey ?? ""]
            if let name = step.pixName, !name.isEmpty { lines.append("Favorecido: \(name)") }
            try await whatsapp.sendText(chatId: chatId, text: lines.joined(separator: "\n"), typingSeconds: step.typingSeconds)

        case .quoteImage:
            guard let quote else { throw RunError(message: "Orçamento indisponível.") }
            let output = try await serialQuote { try await quote.renderCurrentQuoteImage() }
            try await whatsapp.sendFile(chatId: chatId, data: output.data, mime: output.mime, kind: "image",
                                        caption: text, typingSeconds: step.typingSeconds)
            await recordQuoteSent(.quote, chat: chat)

        case .quoteProposal:
            guard let proposal = quote?.lastProposal else {
                throw RunError(message: "Nenhuma proposta em PDF gerada ainda. Gere na aba Orçamento → Proposta em PDF.")
            }
            try await whatsapp.sendFile(chatId: chatId, data: proposal.data, mime: proposal.mime, kind: "document",
                                        caption: text, filename: proposal.fileName, typingSeconds: step.typingSeconds)
            await recordQuoteSent(.proposal, chat: chat)

        case .addToColumn:
            if let column = step.columnId { store.add(chat: chat, toColumn: column) }
        case .removeFromColumn:
            if let column = step.columnId { store.remove(chat: chat, fromColumn: column) }
        case .removeFromAllColumns:
            store.remove(chat: chat, fromColumn: nil)

        case .addLabel:
            if let label = step.labelId { try? await whatsapp.labels(chatId: chatId, add: [label]) }
        case .removeLabel:
            if let label = step.labelId { try? await whatsapp.labels(chatId: chatId, remove: [label]) }
        case .removeAllLabels:
            try? await whatsapp.labels(chatId: chatId, removeAll: true)

        case .markUnread:
            try? await whatsapp.markUnread(chatId: chatId)
        case .unpinChat:
            try? await whatsapp.unpin(chatId: chatId)

        case .runReply:
            if let reply = store.reply(id: step.replyId) {
                try await execute(reply: reply, chat: chat, depth: depth + 1, job: job)
            }
        }
    }

    /// Guarda no cliente o valor, o modelo e a medida do orçamento que acabou de sair.
    private func recordQuoteSent(_ kind: CRMEvent.Kind, chat: ActiveChat) async {
        let info = await quote?.currentSummary()
        if let info { store?.setQuote(info, for: chat) }
        EventLog.shared.record(kind, chat: chat, title: info?.model, value: info?.value)
    }

    /// Variáveis aceitas no texto: #primeiroNome, #nome, #numero.
    func fill(_ text: String, chat: ActiveChat) -> String {
        let number = chat.phone.map { ChatKey.digits($0) } ?? ""
        return text
            .replacingOccurrences(of: "#primeiroNome", with: chat.firstName)
            .replacingOccurrences(of: "#nome", with: chat.name)
            .replacingOccurrences(of: "#numero", with: number)
    }
}
