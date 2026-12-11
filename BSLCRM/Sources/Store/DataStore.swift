import Foundation
import SwiftUI
import UIKit

/// Guarda tudo do app (Kanban, respostas rápidas, anotações) no próprio iPad.
/// Arquivos: Application Support/BSLCRM/data.json e a pasta Media/.
@MainActor
final class DataStore: ObservableObject {
    @Published var data: AppData {
        didSet {
            // O índice só depende de quais cartões estão em quais colunas: anotação, nome,
            // resposta rápida etc. não obrigam a recalcular os ~13 mil cartões.
            let signature = Self.columnsSignature(data.columns)
            if signature != indexSignature { indexSignature = signature; invalidateIndex() }
            scheduleSave()
        }
    }

    let baseURL: URL
    let mediaURL: URL
    private var dataURL: URL { baseURL.appendingPathComponent("data.json") }
    private var saveTask: Task<Void, Never>?
    /// Há mudança ainda não gravada.
    private var dirty = false
    private var cachedIndex: [String: [String]]? // chave da conversa → ids de coluna
    private var indexSignature: [String] = []
    /// id do cartão → chave (evita refazer a conta do número a cada mudança).
    private var keyCache: [String: String] = [:]
    /// Grava em segundo plano: a tela não trava enquanto os dados são salvos.
    private let saveQueue = DispatchQueue(label: "bslcrm.save", qos: .utility)

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let base = support.appendingPathComponent("BSLCRM", isDirectory: true)
        let media = base.appendingPathComponent("Media", isDirectory: true)
        try? FileManager.default.createDirectory(at: media, withIntermediateDirectories: true)
        baseURL = base
        mediaURL = media
        let file = base.appendingPathComponent("data.json")
        if let raw = try? Data(contentsOf: file), let decoded = try? JSONDecoder.bsl.decode(AppData.self, from: raw) {
            let merged = Self.mergingOldPhones(decoded)
            let cleaned = Self.archivingKanbanCards(merged, in: base)
            data = cleaned
            // Tirou os cartões: regrava já, para a próxima abertura nem ler os 13 mil.
            if Self.hasCards(merged), !Self.hasCards(cleaned) { Self.write(cleaned, to: file) }
        } else {
            data = .starter
        }
    }

    /// O Kanban saiu do app: os cartões (eram ~13 mil) não são mais carregados nem regravados a cada mudança.
    /// Antes de tirar, guarda uma cópia das colunas com os cartões em kanban-arquivo.json (uma vez).
    nonisolated private static func hasCards(_ data: AppData) -> Bool {
        data.columns.contains { !$0.cards.isEmpty }
    }

    nonisolated static func archivingKanbanCards(_ input: AppData, in folder: URL) -> AppData {
        guard hasCards(input) else { return input }
        let archive = folder.appendingPathComponent("kanban-arquivo.json")
        if !FileManager.default.fileExists(atPath: archive.path) {
            guard let encoded = try? JSONEncoder.bsl.encode(input.columns),
                  (try? encoded.write(to: archive, options: .atomic)) != nil else { return input }
        }
        var out = input
        for i in out.columns.indices { out.columns[i].cards = [] }
        return out
    }

    /// Conversa que entrou ou saiu de colunas (para etiquetas do WhatsApp e relatórios).
    struct CardChange {
        let chatId: String
        let key: String
        let name: String
        let added: [String]
        let removed: [String]
    }

    /// Chamado depois de cada mudança de coluna feita pelo app.
    var onCardsChanged: ((CardChange) -> Void)?

    /// Junta o que estava separado pelo número antigo sem o 9 (mesmo cartão duas vezes na coluna,
    /// anotação e nome guardados com a chave antiga).
    static func mergingOldPhones(_ input: AppData) -> AppData {
        var out = input
        for i in out.columns.indices {
            var seen = Set<String>()
            out.columns[i].cards = out.columns[i].cards.filter { seen.insert($0.key).inserted }
        }
        var notes: [String: ChatNote] = [:]
        for var note in out.notes {
            note.id = ChatKey.phoneKey(note.id)
            if let other = notes[note.id], other.text != note.text {
                note.text = other.updatedAt > note.updatedAt ? other.text + "\n\n" + note.text : note.text + "\n\n" + other.text
                note.updatedAt = max(other.updatedAt, note.updatedAt)
            }
            notes[note.id] = note
        }
        out.notes = notes.values.sorted { $0.updatedAt < $1.updatedAt }
        var names: [String: String] = [:]
        for (key, name) in out.contactNames { names[ChatKey.phoneKey(key)] = name }
        out.contactNames = names
        return out
    }

    // MARK: - Persistência

    private func scheduleSave() {
        dirty = true
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled, let self else { return }
            self.dirty = false
            let snapshot = self.data
            let url = self.dataURL
            self.saveQueue.async { Self.write(snapshot, to: url) }
        }
    }

    /// Salva já e espera a gravação terminar (restauração de backup).
    func saveNow() {
        saveTask?.cancel()
        dirty = false
        let snapshot = data
        let url = dataURL
        saveQueue.sync { Self.write(snapshot, to: url) }
    }

    /// App indo para segundo plano: grava o que falta fora da tela principal (só se mudou algo),
    /// pedindo ao iPad uns segundos para terminar. Antes isto gravava tudo travando a tela
    /// na saída e de novo na volta.
    func saveInBackground() {
        guard dirty else { return }
        saveTask?.cancel()
        dirty = false
        let snapshot = data
        let url = dataURL
        let app = UIApplication.shared
        var taskId = UIBackgroundTaskIdentifier.invalid
        taskId = app.beginBackgroundTask(withName: "bsl.save") {
            app.endBackgroundTask(taskId)
            taskId = .invalid
        }
        saveQueue.async {
            Self.write(snapshot, to: url)
            DispatchQueue.main.async {
                if taskId != .invalid { app.endBackgroundTask(taskId); taskId = .invalid }
            }
        }
    }

    nonisolated private static func write(_ data: AppData, to url: URL) {
        do {
            let encoded = try JSONEncoder.bsl.encode(data)
            try encoded.write(to: url, options: .atomic)
        } catch {
            print("Falha ao salvar dados:", error)
        }
    }

    /// Resumo das colunas (id, quantidade, primeiro e último cartão): muda quando algum cartão entra ou sai.
    private static func columnsSignature(_ columns: [KanbanColumn]) -> [String] {
        columns.map { "\($0.id)|\($0.cards.count)|\($0.cards.first?.id ?? "")|\($0.cards.last?.id ?? "")" }
    }

    func mediaFileURL(_ name: String) -> URL { mediaURL.appendingPathComponent(name) }

    /// Copia um arquivo escolhido pelo usuário para a pasta de mídia.
    func importMedia(from url: URL) throws -> (file: String, mime: String) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let ext = url.pathExtension.lowercased()
        let name = UUID().uuidString + (ext.isEmpty ? "" : "." + ext)
        try FileManager.default.copyItem(at: url, to: mediaFileURL(name))
        return (name, Self.mime(forExtension: ext))
    }

    static func mime(forExtension ext: String) -> String {
        switch ext {
        case "ogg", "opus": return "audio/ogg"
        case "mp3": return "audio/mpeg"
        case "m4a", "aac": return "audio/mp4"
        case "wav": return "audio/wav"
        case "jpg", "jpeg": return "image/jpeg"
        case "png": return "image/png"
        case "heic": return "image/heic"
        case "webp": return "image/webp"
        case "gif": return "image/gif"
        case "mp4": return "video/mp4"
        case "mov": return "video/quicktime"
        case "pdf": return "application/pdf"
        default: return "application/octet-stream"
        }
    }

    /// Substitui tudo pelos dados importados (apagando a mídia antiga não usada).
    func replaceAll(with newData: AppData) {
        data = Self.archivingKanbanCards(newData, in: baseURL)
        invalidateIndex()
        saveNow()
        cleanUnusedMedia()
    }

    func cleanUnusedMedia() {
        let used = Set(data.replies.flatMap { $0.steps.compactMap(\.mediaFile) })
        let files = (try? FileManager.default.contentsOfDirectory(atPath: mediaURL.path)) ?? []
        for file in files where !used.contains(file) {
            try? FileManager.default.removeItem(at: mediaFileURL(file))
        }
    }

    // MARK: - Kanban

    private func invalidateIndex() { cachedIndex = nil }

    private var index: [String: [String]] {
        if let cachedIndex { return cachedIndex }
        var built: [String: [String]] = [:]
        for column in data.columns {
            for card in column.cards {
                let key: String
                if let cached = keyCache[card.id] { key = cached } else { key = card.key; keyCache[card.id] = key }
                built[key, default: []].append(column.id)
            }
        }
        cachedIndex = built
        return built
    }

    func columnIds(forKeys keys: [String]) -> [String] {
        var result: [String] = []
        for key in keys { for id in index[key] ?? [] where !result.contains(id) { result.append(id) } }
        return result
    }

    func columns(for chat: ActiveChat) -> [KanbanColumn] {
        let ids = columnIds(forKeys: chat.keys)
        return data.columns.filter { ids.contains($0.id) }
    }

    func column(id: String) -> KanbanColumn? { data.columns.first { $0.id == id } }

    /// Coloca a conversa na coluna (sem duplicar).
    func add(chat: ActiveChat, toColumn columnId: String, exclusive: Bool = false) {
        let before = columnIds(forKeys: chat.keys)
        defer { notify(chatId: chat.id, keys: chat.keys, name: chat.name, before: before) }
        var newData = data
        if exclusive { Self.removeKeys(chat.keys, from: &newData, exceptColumn: columnId) }
        guard let index = newData.columns.firstIndex(where: { $0.id == columnId }) else { return }
        let keys = Set(chat.keys)
        if !newData.columns[index].cards.contains(where: { keys.contains($0.key) }) {
            newData.columns[index].cards.insert(KanbanCard(id: chat.storageId, name: chat.name, addedAt: Date()), at: 0)
        }
        for key in chat.keys where !chat.name.isEmpty { newData.contactNames[key] = chat.name }
        data = newData
    }

    func remove(chat: ActiveChat, fromColumn columnId: String?) {
        let before = columnIds(forKeys: chat.keys)
        defer { notify(chatId: chat.id, keys: chat.keys, name: chat.name, before: before) }
        var newData = data
        if let columnId {
            let keys = Set(chat.keys)
            if let index = newData.columns.firstIndex(where: { $0.id == columnId }) {
                newData.columns[index].cards.removeAll { keys.contains($0.key) }
            }
        } else {
            Self.removeKeys(chat.keys, from: &newData, exceptColumn: nil)
        }
        data = newData
    }

    private static func removeKeys(_ keys: [String], from data: inout AppData, exceptColumn: String?) {
        let keySet = Set(keys)
        for i in data.columns.indices where data.columns[i].id != exceptColumn {
            data.columns[i].cards.removeAll { keySet.contains($0.key) }
        }
    }

    /// Move um cartão (arrastar e soltar no Kanban).
    func move(cardKey: String, from sourceId: String, to targetId: String) {
        guard sourceId != targetId else { return }
        let before = columnIds(forKeys: [cardKey])
        let original = column(id: sourceId)?.cards.first { $0.key == cardKey }
        defer { if let original { notify(chatId: original.id, keys: [cardKey], name: original.name, before: before) } }
        var newData = data
        guard let s = newData.columns.firstIndex(where: { $0.id == sourceId }),
              let t = newData.columns.firstIndex(where: { $0.id == targetId }),
              let c = newData.columns[s].cards.firstIndex(where: { $0.key == cardKey }) else { return }
        var card = newData.columns[s].cards.remove(at: c)
        card.addedAt = Date()
        if !newData.columns[t].cards.contains(where: { $0.key == cardKey }) {
            newData.columns[t].cards.insert(card, at: 0)
        }
        data = newData
    }

    func removeCard(key: String, fromColumn columnId: String) {
        guard let i = data.columns.firstIndex(where: { $0.id == columnId }) else { return }
        let before = columnIds(forKeys: [key])
        let card = data.columns[i].cards.first { $0.key == key }
        data.columns[i].cards.removeAll { $0.key == key }
        if let card { notify(chatId: card.id, keys: [key], name: card.name, before: before) }
    }

    private func notify(chatId: String, keys: [String], name: String, before: [String]) {
        let after = columnIds(forKeys: keys)
        let added = after.filter { !before.contains($0) }
        let removed = before.filter { !after.contains($0) }
        guard !added.isEmpty || !removed.isEmpty else { return }
        onCardsChanged?(CardChange(chatId: chatId, key: keys.first ?? ChatKey.normalize(chatId), name: name, added: added, removed: removed))
    }

    /// Contato salvo como "Nome Segmento": guarda o nome e o segmento e atualiza os cartões.
    func saveContactInfo(chat: ActiveChat, fullName: String, segment: String?) {
        var newData = data
        let keys = Set(chat.keys)
        for key in keys {
            newData.contactNames[key] = fullName
            if let segment, !segment.isEmpty {
                var segments = newData.segments ?? [:]
                segments[key] = segment
                newData.segments = segments
            }
        }
        for i in newData.columns.indices {
            for j in newData.columns[i].cards.indices where keys.contains(newData.columns[i].cards[j].key) {
                newData.columns[i].cards[j].name = fullName
            }
        }
        data = newData
    }

    func quote(forKeys keys: [String]) -> QuoteInfo? {
        guard let quotes = data.quotes else { return nil }
        for key in keys { if let value = quotes[key] { return value } }
        return nil
    }

    func setQuote(_ info: QuoteInfo, for chat: ActiveChat) {
        var quotes = data.quotes ?? [:]
        for key in chat.keys { quotes[key] = info }
        data.quotes = quotes
    }

    func segment(forKeys keys: [String]) -> String? {
        for key in keys { if let value = data.segments?[key] { return value } }
        return nil
    }

    /// Nome do contato: o salvo pelo app, o do cartão ou o número.
    func displayName(forKey key: String) -> String? {
        if let name = data.contactNames[key], !name.isEmpty { return name }
        for column in data.columns { if let card = column.cards.first(where: { $0.key == key }) { return card.name } }
        return nil
    }

    // MARK: - Anotações

    func note(forKeys keys: [String]) -> ChatNote? {
        data.notes.first { keys.contains($0.id) }
    }

    func setNote(_ text: String, for chat: ActiveChat) {
        let keys = chat.keys
        var notes = data.notes.filter { !keys.contains($0.id) }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, let key = keys.first {
            notes.append(ChatNote(id: key, text: text, updatedAt: Date()))
        }
        data.notes = notes
    }

    // MARK: - Respostas

    func category(id: String?) -> ReplyCategory? {
        guard let id else { return nil }
        return data.categories.first { $0.id == id }
    }

    func reply(id: String?) -> QuickReply? {
        guard let id else { return nil }
        return data.replies.first { $0.id == id }
    }

    func upsert(_ reply: QuickReply) {
        if let i = data.replies.firstIndex(where: { $0.id == reply.id }) {
            data.replies[i] = reply
        } else {
            data.replies.insert(reply, at: 0)
        }
    }

    func deleteReply(id: String) {
        data.replies.removeAll { $0.id == id }
    }

    /// Arrastar no painel: põe a resposta no lugar de outra e na mesma pasta (categoria) dela.
    func moveReply(id: String, onto targetId: String) {
        guard id != targetId,
              let from = data.replies.firstIndex(where: { $0.id == id }),
              let to = data.replies.firstIndex(where: { $0.id == targetId }) else { return }
        var replies = data.replies
        var item = replies.remove(at: from)
        item.categoryId = replies.first(where: { $0.id == targetId })?.categoryId
        guard let target = replies.firstIndex(where: { $0.id == targetId }) else { return }
        // Descendo, fica depois do alvo; subindo, antes.
        replies.insert(item, at: from < to ? target + 1 : target)
        data.replies = replies
    }

    /// Arrastar para o título de uma pasta: a resposta vai para o começo dela.
    func moveReply(id: String, toCategory categoryId: String?) {
        guard let from = data.replies.firstIndex(where: { $0.id == id }) else { return }
        let valid = categoryId.flatMap { category(id: $0)?.id }
        let known = Set(data.categories.map(\.id))
        let inFolder: (QuickReply) -> Bool = { reply in
            if let valid { return reply.categoryId == valid }
            return reply.categoryId.map { !known.contains($0) } ?? true
        }
        guard !inFolder(data.replies[from]) else { return } // já está nessa pasta
        var replies = data.replies
        var item = replies.remove(at: from)
        item.categoryId = valid
        if let first = replies.firstIndex(where: inFolder) {
            replies.insert(item, at: first)
        } else {
            replies.append(item)
        }
        data.replies = replies
    }
}

extension JSONEncoder {
    static var bsl: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

extension JSONDecoder {
    static var bsl: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
