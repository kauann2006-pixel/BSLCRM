import Foundation
import SwiftUI
import UIKit
import CryptoKit

/// Backup automático: uma vez por dia grava Kanban, respostas (com áudios, vídeos e imagens),
/// anotações e segmentos num arquivo .bslbackup na pasta escolhida (iCloud Drive, Google Drive…),
/// fora do app — se o app for apagado, o backup continua lá. Restaura em Ajustes → Restaurar backup.
@MainActor
final class AutoBackup: ObservableObject {
    static let shared = AutoBackup()

    @Published private(set) var folderName: String?
    @Published private(set) var lastBackup: Date?
    @Published private(set) var running = false
    @Published private(set) var lastError: String?

    private static let bookmarkKey = "bsl.backupBookmark"
    private static let lastKey = "bsl.lastAutoBackup"
    private static let hashKey = "bsl.lastAutoBackupHash"
    /// Quantos arquivos ficam na pasta (os mais antigos são apagados).
    static let keep = 3

    private init() {
        lastBackup = UserDefaults.standard.object(forKey: Self.lastKey) as? Date
        folderName = resolveFolder()?.lastPathComponent
    }

    // MARK: Pasta

    func setFolder(_ url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let bookmark = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            UserDefaults.standard.set(bookmark, forKey: Self.bookmarkKey)
            UserDefaults.standard.removeObject(forKey: Self.hashKey)
            folderName = url.lastPathComponent
            lastError = nil
        } catch {
            lastError = "Não consegui guardar a pasta: \(error.localizedDescription)"
        }
    }

    func clearFolder() {
        UserDefaults.standard.removeObject(forKey: Self.bookmarkKey)
        folderName = nil
    }

    private func resolveFolder() -> URL? {
        guard let bookmark = UserDefaults.standard.data(forKey: Self.bookmarkKey) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil,
                                 bookmarkDataIsStale: &stale) else { return nil }
        if stale, let fresh = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(fresh, forKey: Self.bookmarkKey)
        }
        return url
    }

    // MARK: Fazer o backup

    /// Faz o backup se passou mais de 20 h do último (chamado ao abrir o app).
    func runIfDue(store: DataStore) {
        guard folderName != nil else { return }
        if let lastBackup, Date().timeIntervalSince(lastBackup) < 20 * 3600 { return }
        run(store: store, force: false)
    }

    func run(store: DataStore, force: Bool) {
        guard !running, let folder = resolveFolder() else {
            if resolveFolder() == nil { lastError = "Escolha a pasta do backup." }
            return
        }
        running = true
        lastError = nil
        let snapshot = store.data
        let mediaURL = store.mediaURL
        let lastHash = force ? nil : UserDefaults.standard.string(forKey: Self.hashKey)
        // O iPad dá um tempo extra para terminar mesmo se o app for para segundo plano.
        var taskId = UIBackgroundTaskIdentifier.invalid
        taskId = UIApplication.shared.beginBackgroundTask(withName: "backup") {
            UIApplication.shared.endBackgroundTask(taskId)
        }
        Task.detached(priority: .utility) {
            let result = Result { try Self.write(snapshot, mediaURL: mediaURL, folder: folder, skipIfHash: lastHash) }
            await MainActor.run {
                self.running = false
                switch result {
                case .success(let hash):
                    let now = Date()
                    self.lastBackup = now
                    UserDefaults.standard.set(now, forKey: Self.lastKey)
                    if let hash { UserDefaults.standard.set(hash, forKey: Self.hashKey) }
                case .failure(let error):
                    self.lastError = error.localizedDescription
                }
                UIApplication.shared.endBackgroundTask(taskId)
            }
        }
    }

    struct BackupError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Grava "BSL-CRM-backup-AAAA-MM-DD.bslbackup" (formato BSLPK1). Se nada mudou desde o último
    /// backup, não grava outro arquivo. Devolve a impressão digital dos dados.
    nonisolated private static func write(_ data: AppData, mediaURL: URL, folder: URL, skipIfHash: String?) throws -> String? {
        let json = try JSONEncoder.bsl.encode(data)
        let mediaFiles = Array(Set(data.replies.flatMap { $0.steps.compactMap(\.mediaFile) })).sorted()

        var hasher = SHA256()
        hasher.update(data: json)
        for file in mediaFiles {
            hasher.update(data: Data(file.utf8))
            let size = (try? FileManager.default.attributesOfItem(atPath: mediaURL.appendingPathComponent(file).path)[.size] as? Int) ?? 0
            hasher.update(data: Data("\(size)".utf8))
        }
        let hash = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        if hash == skipIfHash { return hash }

        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }

        let day = Date().formatted(.iso8601.year().month().day())
        let name = "BSL-CRM-backup-\(day).bslbackup"
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".bslbackup")
        defer { try? FileManager.default.removeItem(at: temp) }
        try writePack(to: temp, json: json, mediaURL: mediaURL, mediaFiles: mediaFiles)

        // Copia para a pasta escolhida com coordenação de arquivo (iCloud Drive e outros).
        var coordinationError: NSError?
        var copyError: Error?
        let target = folder.appendingPathComponent(name)
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forReplacing, error: &coordinationError) { url in
            do {
                if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
                try FileManager.default.copyItem(at: temp, to: url)
            } catch { copyError = error }
        }
        if let error = coordinationError ?? copyError as NSError? {
            throw BackupError(message: "Não consegui gravar na pasta do backup: \(error.localizedDescription)")
        }

        // Mantém só os mais recentes.
        let existing = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("BSL-CRM-backup-") && $0.pathExtension == "bslbackup" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
        for old in existing.dropFirst(keep) {
            NSFileCoordinator().coordinate(writingItemAt: old, options: .forDeleting, error: nil) { url in
                try? FileManager.default.removeItem(at: url)
            }
        }
        return hash
    }

    /// Formato BSLPK1: "BSLPK1" + itens [u16 tamanho do nome][nome][u64 tamanho][bytes] + u16 0.
    nonisolated private static func writePack(to url: URL, json: Data, mediaURL: URL, mediaFiles: [String]) throws {
        FileManager.default.createFile(atPath: url.path, contents: nil)
        let out = try FileHandle(forWritingTo: url)
        defer { try? out.close() }
        func bigEndian<T: FixedWidthInteger>(_ value: T) -> Data { withUnsafeBytes(of: value.bigEndian) { Data($0) } }
        func header(_ name: String, size: UInt64) throws {
            let nameData = Data(name.utf8)
            try out.write(contentsOf: bigEndian(UInt16(nameData.count)) + nameData + bigEndian(size))
        }
        try out.write(contentsOf: Data("BSLPK1".utf8))
        try header("data.json", size: UInt64(json.count))
        try out.write(contentsOf: json)
        for file in mediaFiles {
            let source = mediaURL.appendingPathComponent(file)
            guard let input = try? FileHandle(forReadingFrom: source),
                  let size = try? FileManager.default.attributesOfItem(atPath: source.path)[.size] as? Int else { continue }
            defer { try? input.close() }
            try header("media/" + file, size: UInt64(size))
            var remaining = size
            while remaining > 0 {
                guard let chunk = try input.read(upToCount: min(remaining, 4 << 20)), !chunk.isEmpty else {
                    throw BackupError(message: "Erro lendo \(file).")
                }
                try out.write(contentsOf: chunk)
                remaining -= chunk.count
            }
        }
        try out.write(contentsOf: bigEndian(UInt16(0)))
    }
}
