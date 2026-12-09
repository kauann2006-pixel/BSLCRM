import Foundation

// MARK: - Kanban

struct KanbanCard: Codable, Identifiable, Hashable {
    /// Identificador da conversa: número (ex.: 5549999999999) ou "xxxx@lid".
    var id: String
    var name: String
    var addedAt: Date?

    /// Chave usada para comparar conversas (parte antes do "@").
    var key: String { ChatKey.normalize(id) }
}

struct KanbanColumn: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var colorHex: String
    var cards: [KanbanCard]
}

// MARK: - Respostas rápidas

struct ReplyCategory: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var colorHex: String
}

enum StepKind: String, Codable, CaseIterable {
    case text
    case audio
    case image
    case video
    case document
    case contact
    case pix
    case quoteImage        // imagem do orçamento montado na aba Orçamento
    case quoteProposal     // última proposta em PDF gerada na aba Orçamento
    case addToColumn
    case removeFromColumn
    case removeFromAllColumns
    case addLabel
    case removeLabel
    case removeAllLabels
    case markUnread
    case unpinChat
    case runReply

    var title: String {
        switch self {
        case .text: return "Texto"
        case .audio: return "Áudio"
        case .image: return "Imagem"
        case .video: return "Vídeo"
        case .document: return "Arquivo"
        case .contact: return "Contato"
        case .pix: return "Pix"
        case .quoteImage: return "Orçamento (imagem)"
        case .quoteProposal: return "Proposta (PDF)"
        case .addToColumn: return "Mover para coluna"
        case .removeFromColumn: return "Tirar da coluna"
        case .removeFromAllColumns: return "Tirar de todas as colunas"
        case .addLabel: return "Adicionar etiqueta"
        case .removeLabel: return "Remover etiqueta"
        case .removeAllLabels: return "Remover todas as etiquetas"
        case .markUnread: return "Marcar como não lida"
        case .unpinChat: return "Desafixar conversa"
        case .runReply: return "Executar outra resposta"
        }
    }

    var symbol: String {
        switch self {
        case .text: return "text.bubble"
        case .audio: return "waveform"
        case .image: return "photo"
        case .video: return "video"
        case .document: return "doc"
        case .contact: return "person.crop.circle"
        case .pix: return "brazilianrealsign.circle"
        case .quoteImage: return "doc.richtext"
        case .quoteProposal: return "doc.text.fill"
        case .addToColumn: return "rectangle.stack.badge.plus"
        case .removeFromColumn: return "rectangle.stack.badge.minus"
        case .removeFromAllColumns: return "rectangle.stack"
        case .addLabel: return "tag"
        case .removeLabel: return "tag.slash"
        case .removeAllLabels: return "tag.slash.fill"
        case .markUnread: return "envelope.badge"
        case .unpinChat: return "pin.slash"
        case .runReply: return "bolt"
        }
    }

    var sendsMessage: Bool {
        switch self {
        case .text, .audio, .image, .video, .document, .contact, .pix, .quoteImage, .quoteProposal: return true
        default: return false
        }
    }
}

struct ReplyStep: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var kind: StepKind
    /// Texto da mensagem ou legenda.
    var text: String?
    /// Nome do arquivo de mídia na pasta Media.
    var mediaFile: String?
    var mediaMime: String?
    var fileName: String?
    /// Espera antes deste passo (segundos).
    var waitSeconds: Double = 0
    /// Tempo mostrando "digitando…" / "gravando áudio…" (segundos).
    var typingSeconds: Double = 0
    var columnId: String?
    var labelId: String?
    var contactId: String?
    var contactName: String?
    var pixKey: String?
    var pixKeyType: String?
    var pixName: String?
    var replyId: String?

    init(kind: StepKind) { self.kind = kind }
}

struct QuickReply: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var title: String
    var categoryId: String?
    var steps: [ReplyStep]
}

// MARK: - Anotações

struct ChatNote: Codable, Identifiable, Hashable {
    /// Chave da conversa (ver `ChatKey`).
    var id: String
    var text: String
    var updatedAt: Date
}

// MARK: - Dados do app

struct AppData: Codable {
    var version = 1
    var columns: [KanbanColumn] = []
    var categories: [ReplyCategory] = []
    var replies: [QuickReply] = []
    var notes: [ChatNote] = []
    /// Nomes conhecidos dos contatos (chave → nome).
    var contactNames: [String: String] = [:]

    static var starter: AppData {
        var data = AppData()
        let names = ["Lead novo", "Em atendimento", "Orçamento enviado", "Negociando", "Fechado", "Perdido"]
        let colors = ["#ff3345", "#ff8a3d", "#ffd23f", "#3fa7ff", "#35c759", "#8e8e93"]
        data.columns = zip(names, colors).map { KanbanColumn(id: UUID().uuidString, name: $0, colorHex: $1, cards: []) }
        let category = ReplyCategory(id: UUID().uuidString, name: "Geral", colorHex: "#ff3345")
        data.categories = [category]
        var hello = ReplyStep(kind: .text)
        hello.text = "Olá #primeiroNome! Tudo bem? Aqui é da BSL LIGHT 😊"
        hello.typingSeconds = 2
        var quote = ReplyStep(kind: .quoteImage)
        quote.text = "Segue o seu orçamento:"
        data.replies = [
            QuickReply(title: "Saudação", categoryId: category.id, steps: [hello]),
            QuickReply(title: "Enviar orçamento", categoryId: category.id, steps: [quote])
        ]
        return data
    }
}

// MARK: - Identificação de conversas

enum ChatKey {
    /// "5549999999999@c.us" → "5549999999999"; "123@lid" → "123".
    static func normalize(_ id: String) -> String {
        let base = id.split(separator: "@", maxSplits: 1).first.map(String.init) ?? id
        return base.filter { $0.isNumber || $0.isLetter }
    }

    /// Id que o WhatsApp Web entende para abrir a conversa.
    static func whatsappId(_ id: String) -> String {
        if id.contains("@") { return id }
        return id + "@c.us"
    }
}

/// Conversa aberta no WhatsApp Web, enviada pelo bridge.js.
struct ActiveChat: Codable, Equatable {
    var id: String
    var phone: String?
    var lid: String?
    var name: String
    var isGroup: Bool

    var keys: [String] {
        var keys: [String] = []
        for value in [phone, lid, id].compactMap({ $0 }) {
            let key = ChatKey.normalize(value)
            if !key.isEmpty, !keys.contains(key) { keys.append(key) }
        }
        return keys
    }

    /// Id preferido para guardar no Kanban: o número, quando conhecido.
    var storageId: String {
        if let phone { return ChatKey.normalize(phone) }
        if id.hasSuffix("@lid") { return id }
        return ChatKey.normalize(id)
    }

    var firstName: String {
        name.split(separator: " ").first.map(String.init) ?? name
    }
}
