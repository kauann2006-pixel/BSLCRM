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
        start(title: reply.title) { runner in
            try await runner.execute(reply: reply, chat: chat, depth: 0)
        }
    }

    /// Envia um único passo (usado pelo botão "Colar orçamento").
    func run(step: ReplyStep, title: String, on chat: ActiveChat) {
        start(title: title) { runner in
            runner.progress = Progress(title: title, step: 1, total: 1, detail: step.kind.title)
            try await runner.execute(step: step, chat: chat, depth: 0)
        }
    }

    private func start(title: String, _ body: @escaping (ReplyRunner) async throws -> Void) {
        guard !isRunning else {
            toasts?.show("Aguarde: ainda estou enviando \"\(progress?.title ?? "")\".", error: true)
            return
        }
        progress = Progress(title: title, step: 0, total: 1, detail: "Preparando…")
        task = Task { [weak self] in
            guard let self else { return }
            do {
                try await body(self)
                if !Task.isCancelled { self.toasts?.show("\"\(title)\" enviado.") }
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
                progress = Progress(title: reply.title, step: index + 1, total: reply.steps.count, detail: step.kind.title)
            }
            try await execute(step: step, chat: chat, depth: depth)
        }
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

        case .quoteProposal:
            guard let proposal = quote?.lastProposal else {
                throw RunError(message: "Nenhuma proposta em PDF gerada ainda. Gere na aba Orçamento → Proposta em PDF.")
            }
            try await whatsapp.sendFile(chatId: chatId, data: proposal.data, mime: proposal.mime, kind: "document",
                                        caption: text, filename: proposal.fileName, typingSeconds: step.typingSeconds)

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

    /// Variáveis aceitas no texto: #primeiroNome, #nome, #numero.
    func fill(_ text: String, chat: ActiveChat) -> String {
        let number = chat.phone.map { ChatKey.normalize($0) } ?? ""
        return text
            .replacingOccurrences(of: "#primeiroNome", with: chat.firstName)
            .replacingOccurrences(of: "#nome", with: chat.name)
            .replacingOccurrences(of: "#numero", with: number)
    }
}
