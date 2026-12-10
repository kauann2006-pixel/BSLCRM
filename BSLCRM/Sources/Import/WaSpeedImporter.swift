import Foundation
#if canImport(Compression)
import Compression
#endif

/// Importa o "save" da WaSpeed (chrome.storage da extensão) para o formato do BSL CRM.
///
/// Aceita o backup em .zip (com a pasta `Local Extension Settings`) ou direto
/// o arquivo `.log` do LevelDB. Áudios, vídeos e imagens viram arquivos na pasta
/// de mídia; tokens e chaves de API do backup são ignorados.
enum WaSpeedImporter {
    struct ImportError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    struct Summary {
        var columns = 0
        var cards = 0
        var categories = 0
        var replies = 0
        var mediaFiles = 0
        var notes = 0
    }

    static let wantedKeys: Set<String> = [
        "userTabs", "categoria", "respostasRapidas", "respostasRapidasAcao", "notes", "contatos"
    ]

    private static let columnPalette = ["#ff3345", "#ff8a3d", "#ffd23f", "#35c759", "#3fa7ff", "#af52de",
                                        "#ff2d92", "#64d2ff", "#30d158", "#ff9f0a", "#bf5af2", "#8e8e93"]

    /// Faz a importação completa.
    static func importBackup(at url: URL, mediaDirectory: URL, progress: (String) -> Void) throws -> (AppData, Summary) {
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent("waspeed-import-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }
        try FileManager.default.createDirectory(at: mediaDirectory, withIntermediateDirectories: true)

        var logFiles: [URL] = []
        if try isZip(url) {
            progress("Abrindo o arquivo .zip…")
            logFiles = try ZipReader.extractEntries(from: url, to: temp) { name in
                name.contains("Local Extension Settings") && name.lowercased().hasSuffix(".log")
            }
            if logFiles.isEmpty {
                throw ImportError(message: "Não encontrei a pasta \"Local Extension Settings\" da WaSpeed dentro do .zip.")
            }
        } else {
            logFiles = [url]
        }

        progress("Lendo os dados da WaSpeed…")
        var values: [String: Data] = [:]
        // Arquivos .log com número maior são mais recentes.
        for file in logFiles.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let found = try LevelDBLog.readLatestValues(fileURL: file, wanted: wantedKeys, temporaryDirectory: temp)
            values.merge(found) { _, new in new }
        }
        guard !values.isEmpty else {
            throw ImportError(message: "O arquivo não tem dados da WaSpeed (Kanban ou respostas rápidas).")
        }

        var summary = Summary()
        var data = AppData()

        func json(_ key: String, media: Bool = false) throws -> Any? {
            guard let raw = values[key] else { return nil }
            let parser = MediaJSONParser(data: raw, onMedia: media ? { mime, bytes in
                let name = UUID().uuidString + "." + fileExtension(for: mime)
                try bytes.write(to: mediaDirectory.appendingPathComponent(name))
                summary.mediaFiles += 1
                return "media:" + name + "|" + mime
            } : nil)
            var value = try parser.parse()
            // Alguns valores são guardados como texto JSON dentro do JSON.
            if let text = value as? String, let first = text.first, first == "{" || first == "[" {
                value = try MediaJSONParser(data: Data(text.utf8)).parse()
            }
            return value
        }

        // Contatos
        if let contacts = try json("contatos") as? [[String: Any]] {
            for contact in contacts {
                if let id = contact["id"] as? String, let name = contact["name"] as? String, !name.isEmpty {
                    data.contactNames[ChatKey.normalize(id)] = name
                }
            }
        }

        // Kanban (abas)
        progress("Montando o Kanban…")
        var tabsValue = try json("userTabs")
        if let state = (tabsValue as? [String: Any])?["state"] as? [String: Any] { tabsValue = state["userTabs"] ?? state["tabs"] }
        if let tabs = tabsValue as? [[String: Any]] {
            for (index, tab) in tabs.enumerated() {
                guard let id = tab["id"] as? String else { continue }
                let name = ((tab["tag"] as? String) ?? (tab["name"] as? String) ?? "Coluna").trimmingCharacters(in: .whitespaces)
                var seen = Set<String>()
                var cards: [KanbanCard] = []
                for chat in (tab["chats"] as? [[String: Any]]) ?? [] {
                    guard let chatId = chat["id"] as? String else { continue }
                    let key = ChatKey.normalize(chatId)
                    guard !key.isEmpty, seen.insert(key).inserted else { continue }
                    let chatName = (chat["name"] as? String) ?? data.contactNames[key] ?? chatId
                    cards.append(KanbanCard(id: chatId.hasSuffix("@lid") ? chatId : key, name: chatName, addedAt: nil))
                }
                summary.cards += cards.count
                data.columns.append(KanbanColumn(id: id, name: name.isEmpty ? "Coluna" : name,
                                                 colorHex: columnPalette[index % columnPalette.count], cards: cards))
            }
        }
        summary.columns = data.columns.count

        // Categorias
        if let categories = try json("categoria") as? [[String: Any]] {
            for category in categories {
                guard let id = category["id"] as? String else { continue }
                data.categories.append(ReplyCategory(id: id, name: (category["name"] as? String) ?? "Categoria",
                                                     colorHex: (category["hexColor"] as? String) ?? "#ff3345"))
            }
        }
        summary.categories = data.categories.count

        // Respostas rápidas
        progress("Extraindo áudios, vídeos e imagens das respostas rápidas…")
        var actionsById: [String: [[String: Any]]] = [:]
        if let actions = try json("respostasRapidasAcao", media: true) as? [[String: Any]] {
            for item in actions {
                if let id = item["id"] as? String { actionsById[id] = (item["acao"] as? [[String: Any]]) ?? [] }
            }
        }
        progress("Organizando as respostas rápidas…")
        if let replies = try json("respostasRapidas") as? [[String: Any]] {
            for reply in replies {
                guard let id = reply["id"] as? String else { continue }
                var steps: [ReplyStep] = []
                if (reply["type"] as? String) == "script", let script = reply["script"] as? [[String: Any]] {
                    for entry in script {
                        var step = ReplyStep(kind: .runReply)
                        step.replyId = entry["id"] as? String
                        step.waitSeconds = number(entry["timer"])
                        steps.append(step)
                    }
                } else {
                    steps = (actionsById[id] ?? []).compactMap(convertStep)
                }
                data.replies.append(QuickReply(id: id,
                                               title: ((reply["titulo"] as? String) ?? "Resposta").trimmingCharacters(in: .whitespaces),
                                               categoryId: reply["categoria"] as? String,
                                               steps: steps))
            }
        }
        summary.replies = data.replies.count

        // Anotações
        if let notes = try json("notes") as? [[String: Any]] {
            for note in notes {
                guard let user = note["userID"] as? String, let text = note["text"] as? String, !text.isEmpty else { continue }
                let date = Date(timeIntervalSince1970: number(note["id"]) / 1000)
                data.notes.append(ChatNote(id: ChatKey.normalize(user), text: text, updatedAt: date))
            }
        }
        summary.notes = data.notes.count

        return (data, summary)
    }

    // MARK: - Conversão dos passos

    private static func convertStep(_ action: [String: Any]) -> ReplyStep? {
        guard let type = action["type"] as? String else { return nil }
        let p = (action["propriedades"] as? [String: Any]) ?? [:]
        var step: ReplyStep
        switch type {
        case "txt":
            step = ReplyStep(kind: .text)
            step.text = p["mensagem"] as? String
        case "audio", "image", "video", "document", "file":
            let kind: StepKind = type == "audio" ? .audio : type == "image" ? .image : type == "video" ? .video : .document
            step = ReplyStep(kind: kind)
            if let media = p["base64"] as? String, media.hasPrefix("media:") {
                let parts = media.dropFirst(6).split(separator: "|", maxSplits: 1)
                step.mediaFile = parts.first.map(String.init)
                step.mediaMime = parts.count > 1 ? String(parts[1]) : nil
            } else {
                return nil // mídia ausente (ex.: vídeo retirado do backup "leve")
            }
            let caption = (p["mensagem"] as? String) ?? (p["caption"] as? String)
            step.text = (caption?.isEmpty ?? true) ? nil : caption
            step.fileName = p["fileName"] as? String ?? p["nome"] as? String
        case "contact":
            step = ReplyStep(kind: .contact)
            step.contactId = p["userID"] as? String
            step.contactName = p["userName"] as? String
        case "pix":
            step = ReplyStep(kind: .pix)
            step.pixKey = p["key"] as? String
            step.pixKeyType = p["keyType"] as? String
            step.pixName = p["name"] as? String
        case "addCRM":
            step = ReplyStep(kind: .addToColumn)
            step.columnId = p["abaID"] as? String
        case "removeCRM":
            step = ReplyStep(kind: .removeFromColumn)
            step.columnId = p["abaID"] as? String
        case "removeAllCRM":
            step = ReplyStep(kind: .removeFromAllColumns)
        case "addLabel":
            step = ReplyStep(kind: .addLabel)
            step.labelId = p["labelID"].map { "\($0)" }
        case "removeLabel":
            step = ReplyStep(kind: .removeLabel)
            step.labelId = p["labelID"].map { "\($0)" }
        case "removeAllLabel":
            step = ReplyStep(kind: .removeAllLabels)
        case "marcarNaoLido":
            step = ReplyStep(kind: .markUnread)
        case "desfixarChat":
            step = ReplyStep(kind: .unpinChat)
        default:
            return nil
        }
        if let id = action["id"] as? String { step.id = id }
        step.waitSeconds = number(p["aguarde"])
        step.typingSeconds = number(p["composing"])
        return step
    }

    private static func number(_ value: Any?) -> Double {
        switch value {
        case let v as Double: return v
        case let v as Int: return Double(v)
        case let v as String: return Double(v) ?? 0
        default: return 0
        }
    }

    static func fileExtension(for mime: String) -> String {
        switch mime.lowercased() {
        case "audio/ogg", "audio/opus": return "ogg"
        case "audio/mpeg", "audio/mp3": return "mp3"
        case "audio/mp4", "audio/aac", "audio/x-m4a": return "m4a"
        case "audio/wav", "audio/x-wav": return "wav"
        case "image/jpeg", "image/jpg": return "jpg"
        case "image/png": return "png"
        case "image/webp": return "webp"
        case "image/gif": return "gif"
        case "video/mp4": return "mp4"
        case "video/quicktime": return "mov"
        case "application/pdf": return "pdf"
        default: return "bin"
        }
    }

    private static func isZip(_ url: URL) throws -> Bool {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let head = handle.readData(ofLength: 4)
        return head == Data([0x50, 0x4b, 0x03, 0x04])
    }
}

// MARK: - Leitor de .zip (sem dependências)

enum ZipReader {
    /// Extrai as entradas cujo nome passa no filtro. Suporta "store" e "deflate".
    static func extractEntries(from url: URL, to directory: URL, where include: (String) -> Bool) throws -> [URL] {
        var count = 0
        return try extract(from: url) { name in
            guard include(name) else { return nil }
            defer { count += 1 }
            return directory.appendingPathComponent("\(count)-" + (name.split(separator: "/").last.map(String.init) ?? "entrada"))
        }
    }

    /// Extrai cada entrada para o destino que `destination` devolver (nil = pula).
    /// `progress` recebe (entradas processadas, total).
    static func extract(from url: URL, destination: (String) -> URL?,
                        progress: ((Int, Int) -> Void)? = nil) throws -> [URL] {
        let zip = try Data(contentsOf: url, options: .alwaysMapped)
        func u16(_ o: Int) -> Int { Int(zip[o]) | Int(zip[o + 1]) << 8 }
        func u32(_ o: Int) -> Int { u16(o) | u16(o + 2) << 16 }
        func u64(_ o: Int) -> Int { u32(o) | u32(o + 4) << 32 }

        // Fim do diretório central.
        var eocd = -1
        var o = zip.count - 22
        let lowest = max(0, zip.count - 22 - 65_535)
        while o >= lowest {
            if zip[o] == 0x50, zip[o + 1] == 0x4b, zip[o + 2] == 0x05, zip[o + 3] == 0x06 { eocd = o; break }
            o -= 1
        }
        guard eocd >= 0 else { throw WaSpeedImporter.ImportError(message: "O arquivo .zip está incompleto ou corrompido.") }
        var entryCount = u16(eocd + 10)
        var cdOffset = u32(eocd + 16)
        // ZIP64
        if (cdOffset == 0xFFFF_FFFF || entryCount == 0xFFFF), eocd >= 20,
           u32(eocd - 20) == 0x0706_4b50 {
            let z64 = u64(eocd - 20 + 8)
            if u32(z64) == 0x0606_4b50 {
                entryCount = u64(z64 + 32)
                cdOffset = u64(z64 + 48)
            }
        }

        var outputs: [URL] = []
        var p = cdOffset
        for index in 0..<entryCount {
            progress?(index, entryCount)
            guard p + 46 <= zip.count, u32(p) == 0x0201_4b50 else { break }
            let method = u16(p + 10)
            var compressedSize = u32(p + 20)
            var uncompressedSize = u32(p + 24)
            let nameLength = u16(p + 28)
            let extraLength = u16(p + 30)
            let commentLength = u16(p + 32)
            var localOffset = u32(p + 42)
            let name = String(decoding: zip[(p + 46)..<(p + 46 + nameLength)], as: UTF8.self)
                .replacingOccurrences(of: "\\", with: "/")
            // Campo extra ZIP64
            var e = p + 46 + nameLength
            let extraEnd = e + extraLength
            while e + 4 <= extraEnd {
                let id = u16(e), size = u16(e + 2)
                if id == 0x0001 {
                    var f = e + 4
                    if uncompressedSize == 0xFFFF_FFFF { uncompressedSize = u64(f); f += 8 }
                    if compressedSize == 0xFFFF_FFFF { compressedSize = u64(f); f += 8 }
                    if localOffset == 0xFFFF_FFFF { localOffset = u64(f) }
                }
                e += 4 + size
            }
            p = extraEnd + commentLength

            guard !name.hasSuffix("/"), let output = destination(name) else { continue }
            guard u32(localOffset) == 0x0403_4b50 else { continue }
            let dataStart = localOffset + 30 + u16(localOffset + 26) + u16(localOffset + 28)
            guard dataStart + compressedSize <= zip.count else { continue }
            let compressed = zip[dataStart..<(dataStart + compressedSize)]
            try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
            switch method {
            case 0:
                try compressed.write(to: output)
            case 8:
                try inflate(compressed, to: output, expectedSize: uncompressedSize)
            default:
                throw WaSpeedImporter.ImportError(message: "O .zip usa uma compressão não suportada. Descompacte no app Arquivos e escolha o arquivo .log.")
            }
            outputs.append(output)
        }
        return outputs
    }

    private static func inflate(_ input: Data, to output: URL, expectedSize: Int) throws {
        #if canImport(Compression)
        FileManager.default.createFile(atPath: output.path, contents: nil)
        let handle = try FileHandle(forWritingTo: output)
        defer { try? handle.close() }
        let filter = try OutputFilter(.decompress, using: .zlib) { chunk in
            if let chunk { handle.write(chunk) }
        }
        let chunkSize = 4 * 1024 * 1024
        var start = input.startIndex
        while start < input.endIndex {
            let end = min(start + chunkSize, input.endIndex)
            try filter.write(input[start..<end])
            start = end
        }
        try filter.finalize()
        #else
        throw WaSpeedImporter.ImportError(message: "Descompactação indisponível nesta plataforma.")
        #endif
    }
}
