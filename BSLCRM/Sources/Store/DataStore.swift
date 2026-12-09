import Foundation
import SwiftUI

/// Guarda tudo do app (Kanban, respostas rápidas, anotações) no próprio iPad.
/// Arquivos: Application Support/BSLCRM/data.json e a pasta Media/.
@MainActor
final class DataStore: ObservableObject {
    @Published var data: AppData {
        didSet { invalidateIndex(); scheduleSave() }
    }

    let baseURL: URL
    let mediaURL: URL
    private var dataURL: URL { baseURL.appendingPathComponent("data.json") }
    private var saveTask: Task<Void, Never>?
    private var cachedIndex: [String: [String]]? // chave da conversa → ids de coluna

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let base = support.appendingPathComponent("BSLCRM", isDirectory: true)
        let media = base.appendingPathComponent("Media", isDirectory: true)
        try? FileManager.default.createDirectory(at: media, withIntermediateDirectories: true)
        baseURL = base
        mediaURL = media
        let file = base.appendingPathComponent("data.json")
        if let raw = try? Data(contentsOf: file), let decoded = try? JSONDecoder.bsl.decode(AppData.self, from: raw) {
            data = decoded
        } else {
            data = .starter
        }
    }

    // MARK: - Persistência

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        do {
            let encoded = try JSONEncoder.bsl.encode(data)
            try encoded.write(to: dataURL, options: .atomic)
        } catch {
            print("Falha ao salvar dados:", error)
        }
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
        data = newData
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
            for card in column.cards { built[card.key, default: []].append(column.id) }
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
        data.columns[i].cards.removeAll { $0.key == key }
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
