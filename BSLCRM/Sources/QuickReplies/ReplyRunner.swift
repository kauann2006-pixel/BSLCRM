import Foundation
import SwiftUI

/// Executa respostas rápidas (sequências de passos) na conversa aberta.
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

    @Published private(set) var progress: Progress?

    private weak var whatsapp: WhatsAppController?
    private weak var store: DataStore?
    private weak var quote: QuoteController?
    private weak var toasts: ToastCenter?
    private var task: Task<Void, Never>?

    func configure(whatsapp: WhatsAppController, store: DataStore, quote: QuoteController, toasts: ToastCenter) {
        self.whatsapp = whatsapp
        self.store = store
        self.quote = quote
        self.toasts = toasts
    }

    var isRunning: Bool { progress != nil }

    func cancel() {
        task?.cancel()
        task = nil
        progress = nil
        toasts?.show("Envio cancelado.")
    }

    func run(_ reply: QuickReply, on chat: ActiveChat) {
        start(title: reply.title, onSuccess: {
            let log = EventLog.shared
            log.record(.reply, chat: chat, title: reply.title)
        }) { runner in
            try await runner.execute(reply: reply, chat: chat, depth: 0)
        }
    }

    /// Envia um único passo (usado pelo botão "Colar orçamento").
    func run(step: ReplyStep, title: String, on chat: ActiveChat) {
        start(title: title) { runner in
            runner.progress = Progress(title: title, step: 1, total: 1, detail: step.kind.title,
                                       estimates: [runner.estimate(step)])
            try await runner.execute(step: step, chat: chat, depth: 0)
        }
    }

    /// Envia um arquivo do iPad (aba Vídeos) para a conversa aberta.
    func sendLocalFile(_ url: URL, mime: String, isVideo: Bool, title: String, on chat: ActiveChat) {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        start(title: title, onSuccess: { EventLog.shared.record(.video, chat: chat, title: title) }) { runner in
            runner.progress = Progress(title: title, step: 1, total: 1, detail: isVideo ? "Vídeo" : "Imagem",
                                       estimates: [2 + Double(size) / 1_000_000])
            guard let whatsapp = runner.whatsapp else { throw RunError(message: "WhatsApp indisponível.") }
            let data = try Data(contentsOf: url, options: .mappedIfSafe)
            try Task.checkCancellation()
            try await whatsapp.sendFile(chatId: chat.id, data: data, mime: mime, kind: isVideo ? "video" : "image",
                                        filename: url.lastPathComponent)
        }
    }

    private func start(title: String, onSuccess: (() -> Void)? = nil,
                       _ body: @escaping (ReplyRunner) async throws -> Void) {
        guard !isRunning else {
            toasts?.show("Aguarde: ainda estou enviando \"\(progress?.title ?? "")\".", error: true)
            return
        }
        progress = Progress(title: title, step: 0, total: 1, detail: "Preparando…")
        task = Task { [weak self] in
            guard let self else { return }
            do {
                try await body(self)
                if !Task.isCancelled {
                    self.toasts?.show("\"\(title)\" enviado.")
                    onSuccess?()
                }
            } catch is CancellationError {
            } catch {
                if !Task.isCancelled { self.toasts?.show(error.localizedDescription, error: true) }
            }
            self.progress = nil
            self.task = nil
        }
    }

    // MARK: - Execução

    private func execute(reply: QuickReply, chat: ActiveChat, depth: Int) async throws {
        guard depth < 4 else { return }
        for (index, step) in reply.steps.enumerated() {
            try Task.checkCancellation()
            if depth == 0 {
                progress = Progress(title: reply.title, step: index + 1, total: reply.steps.count, detail: step.kind.title,
                                    estimates: reply.steps.map { estimate($0) })
            }
            try await execute(step: step, chat: chat, depth: depth)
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

    private func execute(step: ReplyStep, chat: ActiveChat, depth: Int) async throws {
        guard let whatsapp, let store else { throw RunError(message: "WhatsApp indisponível.") }
        try await pause(step.waitSeconds)
        try Task.checkCancellation()
        let chatId = chat.id
        let text = step.text.map { fill($0, chat: chat) }

        switch step.kind {
        case .text:
            guard let text, !text.isEmpty else { return }
            try await whatsapp.sendText(chatId: chatId, text: text, typingSeconds: step.typingSeconds)

        case .audio, .image, .video, .document:
            guard let file = step.mediaFile,
                  let data = try? Data(contentsOf: store.mediaFileURL(file)) else {
                throw RunError(message: "Arquivo de mídia não encontrado nesta resposta.")
            }
            let mime = step.mediaMime ?? DataStore.mime(forExtension: (file as NSString).pathExtension.lowercased())
            let kind: String
            switch step.kind {
            case .audio: kind = "audio"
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
            let output = try await quote.renderCurrentQuoteImage()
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
                try await execute(reply: reply, chat: chat, depth: depth + 1)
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
