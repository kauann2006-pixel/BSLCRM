import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(CryptoKit)
import CryptoKit
#endif

/// Backup da BSL guardado no GitHub (pasta /backup), criptografado com AES-256-GCM.
/// Só quem tem o código de 20 letras consegue abrir — o repositório é público,
/// mas os dados dos clientes ficam ilegíveis sem o código.
enum BSLBackup {
    static let baseURL = URL(string: "https://raw.githubusercontent.com/kauann2006-pixel/BSLCRM/backup-data/backup/")!

    struct Manifest: Decodable, Equatable {
        struct Part: Decodable, Equatable {
            let file: String
            let size: Int
            let sha256: String
        }
        let version: Int
        let id: String
        let label: String
        let parts: [Part]
        var totalSize: Int { parts.reduce(0) { $0 + $1.size } }
    }

    struct RestoreError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    static func normalize(_ code: String) -> String {
        String(code.uppercased().unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) && $0.isASCII })
    }

    static func fetchManifest() async throws -> Manifest {
        var request = URLRequest(url: baseURL.appendingPathComponent("manifest.json"))
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw RestoreError(message: "Nenhum backup disponível na nuvem.")
        }
        return try JSONDecoder().decode(Manifest.self, from: data)
    }

    /// Baixa, confere, descriptografa e desempacota. A mídia vai direto para `mediaDirectory`.
    static func restore(code: String, manifest: Manifest, mediaDirectory: URL,
                        progress: @escaping @MainActor (String, Double) -> Void) async throws -> AppData {
        #if canImport(CryptoKit)
        let fm = FileManager.default
        let temp = fm.temporaryDirectory.appendingPathComponent("bsl-restore-\(UUID().uuidString)")
        try fm.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: temp) }

        let encrypted = temp.appendingPathComponent("backup.enc")
        fm.createFile(atPath: encrypted.path, contents: nil)
        let output = try FileHandle(forWritingTo: encrypted)
        var done = 0
        for (index, part) in manifest.parts.enumerated() {
            await progress("Baixando parte \(index + 1) de \(manifest.parts.count)…", Double(done) / Double(manifest.totalSize) * 0.8)
            let file = try await download(part)
            try append(file, to: output)
            try? fm.removeItem(at: file)
            done += part.size
            if index == 0 {
                // Confere o código logo na primeira parte, antes de baixar o resto.
                try output.synchronize()
                let reader = try FileHandle(forReadingFrom: encrypted)
                defer { try? reader.close() }
                _ = try Decryptor(reader: reader, code: code).nextChunk()
            }
        }
        try output.close()

        await progress("Abrindo o backup…", 0.85)
        let plain = temp.appendingPathComponent("backup.bin")
        try decrypt(encrypted, to: plain, code: code)
        try? fm.removeItem(at: encrypted)

        await progress("Copiando áudios, vídeos e imagens…", 0.92)
        let json = try unpack(plain, mediaDirectory: mediaDirectory)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(AppData.self, from: json)
        #else
        throw RestoreError(message: "Indisponível nesta plataforma.")
        #endif
    }

    #if canImport(CryptoKit)
    private static func download(_ part: Manifest.Part) async throws -> URL {
        var lastError: Error?
        for attempt in 0..<3 {
            do {
                var request = URLRequest(url: baseURL.appendingPathComponent(part.file))
                request.cachePolicy = .reloadIgnoringLocalCacheData
                request.timeoutInterval = 120
                let (url, response) = try await URLSession.shared.download(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                    throw RestoreError(message: "Falha ao baixar \(part.file).")
                }
                let kept = url.deletingLastPathComponent().appendingPathComponent("bsl-\(UUID().uuidString).part")
                try FileManager.default.moveItem(at: url, to: kept)
                guard try sha256(of: kept) == part.sha256 else {
                    try? FileManager.default.removeItem(at: kept)
                    throw RestoreError(message: "Arquivo \(part.file) veio corrompido.")
                }
                return kept
            } catch {
                lastError = error
                try? await Task.sleep(nanoseconds: UInt64(attempt + 1) * 2_000_000_000)
            }
        }
        throw lastError ?? RestoreError(message: "Falha ao baixar o backup.")
    }

    private static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let data = try handle.read(upToCount: 1 << 20), !data.isEmpty {
            hasher.update(data: data)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func append(_ url: URL, to output: FileHandle) throws {
        let input = try FileHandle(forReadingFrom: url)
        defer { try? input.close() }
        while let data = try input.read(upToCount: 4 << 20), !data.isEmpty {
            try output.write(contentsOf: data)
        }
    }

    private static func decrypt(_ source: URL, to destination: URL, code: String) throws {
        let reader = try FileHandle(forReadingFrom: source)
        defer { try? reader.close() }
        FileManager.default.createFile(atPath: destination.path, contents: nil)
        let writer = try FileHandle(forWritingTo: destination)
        defer { try? writer.close() }
        let decryptor = try Decryptor(reader: reader, code: code)
        while let chunk = try decryptor.nextChunk() {
            try writer.write(contentsOf: chunk)
        }
    }

    /// Lê o formato BSLENC1 pedaço por pedaço.
    private final class Decryptor {
        let reader: FileHandle
        let key: SymmetricKey
        let chunkSize: Int
        let count: Int
        var remaining: UInt64
        var index = 0

        init(reader: FileHandle, code: String) throws {
            self.reader = reader
            guard let head = try reader.read(upToCount: 40), head.count == 40,
                  head.prefix(8) == Data("BSLENC1\0".utf8) else {
                throw RestoreError(message: "Arquivo de backup inválido.")
            }
            let salt = head.subdata(in: 8..<24)
            chunkSize = Int(Self.uint(head, 24, 4))
            remaining = Self.uint(head, 28, 8)
            count = Int(Self.uint(head, 36, 4))
            key = HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: Data(BSLBackup.normalize(code).utf8)),
                                         salt: salt,
                                         info: Data("bslcrm-backup-v1".utf8),
                                         outputByteCount: 32)
        }

        static func uint(_ data: Data, _ offset: Int, _ length: Int) -> UInt64 {
            var value: UInt64 = 0
            for i in 0..<length { value = value << 8 | UInt64(data[data.startIndex + offset + i]) }
            return value
        }

        func nextChunk() throws -> Data? {
            guard index < count else { return nil }
            let size = Int(min(UInt64(chunkSize), remaining))
            guard let sealed = try reader.read(upToCount: size + 16), sealed.count == size + 16 else {
                throw RestoreError(message: "Backup incompleto. Tente de novo.")
            }
            var nonceBytes = Data(count: 4)
            var big = UInt64(index).bigEndian
            nonceBytes.append(Data(bytes: &big, count: 8))
            let box = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: nonceBytes),
                                            ciphertext: sealed.prefix(size),
                                            tag: sealed.suffix(16))
            let aad = Data([index == count - 1 ? 1 : 0])
            let plain: Data
            do {
                plain = try AES.GCM.open(box, using: key, authenticating: aad)
            } catch {
                throw RestoreError(message: index == 0 ? "Código errado. Confira as letras e tente de novo."
                                                       : "Backup corrompido. Tente de novo.")
            }
            remaining -= UInt64(size)
            index += 1
            return plain
        }
    }
    #endif

    /// O arquivo começa com "BSLPK1" (backup convertido, sem criptografia)?
    static func isPack(_ url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        return (try? handle.read(upToCount: 6)) == Data("BSLPK1".utf8)
    }

    /// Importa um arquivo .bslbackup escolhido no app Arquivos.
    static func importPack(_ url: URL, mediaDirectory: URL) throws -> (AppData, WaSpeedImporter.Summary) {
        let json = try unpack(url, mediaDirectory: mediaDirectory)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let data = try decoder.decode(AppData.self, from: json)
        var summary = WaSpeedImporter.Summary()
        summary.columns = data.columns.count
        summary.cards = data.columns.reduce(0) { $0 + $1.cards.count }
        summary.categories = data.categories.count
        summary.replies = data.replies.count
        summary.mediaFiles = Set(data.replies.flatMap { $0.steps.compactMap(\.mediaFile) }).count
        summary.notes = data.notes.count
        return (data, summary)
    }

    /// Desempacota o formato BSLPK1: devolve o data.json e grava as mídias.
    static func unpack(_ url: URL, mediaDirectory: URL) throws -> Data {
        let fm = FileManager.default
        try fm.createDirectory(at: mediaDirectory, withIntermediateDirectories: true)
        let reader = try FileHandle(forReadingFrom: url)
        defer { try? reader.close() }

        func read(_ count: Int) throws -> Data {
            guard let data = try reader.read(upToCount: count), data.count == count else {
                throw RestoreError(message: "Backup incompleto.")
            }
            return data
        }
        func uint(_ data: Data) -> UInt64 { data.reduce(0) { $0 << 8 | UInt64($1) } }

        guard try read(6) == Data("BSLPK1".utf8) else { throw RestoreError(message: "Backup inválido.") }
        var json: Data?
        while true {
            let nameLength = Int(uint(try read(2)))
            if nameLength == 0 { break }
            guard let name = String(data: try read(nameLength), encoding: .utf8) else {
                throw RestoreError(message: "Backup inválido.")
            }
            var size = uint(try read(8))
            if name == "data.json" {
                json = try read(Int(size))
            } else if name.hasPrefix("media/") {
                let file = (name as NSString).lastPathComponent
                guard !file.isEmpty, !file.hasPrefix(".") else { throw RestoreError(message: "Backup inválido.") }
                let target = mediaDirectory.appendingPathComponent(file)
                try? fm.removeItem(at: target)
                fm.createFile(atPath: target.path, contents: nil)
                let writer = try FileHandle(forWritingTo: target)
                defer { try? writer.close() }
                while size > 0 {
                    let piece = Int(min(size, 4 << 20))
                    try writer.write(contentsOf: try read(piece))
                    size -= UInt64(piece)
                }
            } else {
                _ = try read(Int(size))
            }
        }
        guard let json else { throw RestoreError(message: "Backup sem dados.") }
        return json
    }
}
