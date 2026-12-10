import Foundation

/// Um acontecimento do atendimento, guardado para os relatórios.
struct CRMEvent: Codable, Hashable {
    enum Kind: String, Codable {
        case entered        // entrou numa coluna do Kanban
        case left           // saiu de uma coluna
        case reply          // resposta rápida enviada
        case quote          // orçamento (imagem) enviado
        case proposal       // proposta em PDF enviada
        case video          // vídeo/foto da aba Vídeos enviado
        case contactSaved   // contato salvo como "Nome Segmento"
        case followup       // follow-up enviado
    }

    var at: Date
    var kind: Kind
    /// Chave da conversa (ver `ChatKey`).
    var key: String
    var name: String?
    var columnId: String?
    var columnName: String?
    /// Primeira coluna da conversa: ela não estava em nenhuma antes (lead novo).
    var newLead: Bool?
    /// Título da resposta, nome do vídeo ou segmento.
    var title: String?
    /// Valor do orçamento enviado (R$).
    var value: Double?
}

/// Histórico de eventos, só neste iPad: Application Support/BSLCRM/eventos.jsonl (uma linha por evento).
@MainActor
final class EventLog: ObservableObject {
    static let shared = EventLog()

    @Published private(set) var events: [CRMEvent] = []
    private let url: URL

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let base = support.appendingPathComponent("BSLCRM", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        url = base.appendingPathComponent("eventos.jsonl")
        events = Self.load(from: url)
    }

    private static func load(from url: URL) -> [CRMEvent] {
        guard let raw = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        let decoder = JSONDecoder.bsl
        return raw.split(separator: "\n").compactMap { line in
            try? decoder.decode(CRMEvent.self, from: Data(line.utf8))
        }
    }

    func record(_ event: CRMEvent) {
        events.append(event)
        guard var line = try? JSONEncoder.bsl.encode(event) else { return }
        line.append(0x0A)
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: line)
        } else {
            try? line.write(to: url, options: .atomic)
        }
    }

    func record(_ kind: CRMEvent.Kind, chat: ActiveChat, title: String? = nil, value: Double? = nil) {
        record(CRMEvent(at: Date(), kind: kind, key: chat.keys.first ?? chat.storageId, name: chat.name,
                        title: title, value: value))
    }
}

/// Liga o Kanban ao resto: etiquetas do WhatsApp por coluna e o histórico dos relatórios.
@MainActor
enum CRMSync {
    static func attach(store: DataStore, whatsapp: WhatsAppController, toasts: ToastCenter) {
        store.onCardsChanged = { [weak store, weak whatsapp, weak toasts] change in
            guard let store else { return }
            let log = EventLog.shared
            let now = Date()
            let wasEmpty = store.columnIds(forKeys: [change.key]).count == change.added.count
            for id in change.added {
                log.record(CRMEvent(at: now, kind: .entered, key: change.key, name: change.name, columnId: id,
                                    columnName: store.column(id: id)?.name,
                                    newLead: wasEmpty && change.removed.isEmpty ? true : nil))
            }
            for id in change.removed {
                log.record(CRMEvent(at: now, kind: .left, key: change.key, name: change.name, columnId: id,
                                    columnName: store.column(id: id)?.name))
            }

            // Etiquetas: ganha a da coluna em que entrou, perde a das colunas de onde saiu
            // (menos se ainda estiver em outra coluna com a mesma etiqueta).
            let current = store.columnIds(forKeys: [change.key]).compactMap { store.column(id: $0)?.labelId }
            let add = change.added.compactMap { store.column(id: $0)?.labelId }
            let remove = change.removed.compactMap { store.column(id: $0)?.labelId }.filter { !current.contains($0) }
            guard !add.isEmpty || !remove.isEmpty, let whatsapp, whatsapp.isReady else { return }
            Task {
                do {
                    try await whatsapp.labels(chatId: ChatKey.whatsappId(change.chatId), add: add, remove: remove)
                } catch {
                    toasts?.show("Etiqueta não aplicada: \(error.localizedDescription)", error: true)
                }
            }
        }
    }
}
