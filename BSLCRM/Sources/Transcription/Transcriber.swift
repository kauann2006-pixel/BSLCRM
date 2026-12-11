import Foundation
import Security

/// Segredo guardado no Keychain do iPad (nunca no código, nunca mostrado de volta).
struct KeychainSecret {
    let service: String
    private let account = "api-key"

    var isSet: Bool { load() != nil }

    func load() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: account,
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data, let key = String(data: data, encoding: .utf8), !key.isEmpty else { return nil }
        return key
    }

    @discardableResult
    func save(_ key: String) -> Bool {
        delete()
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let item: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                   kSecAttrService as String: service,
                                   kSecAttrAccount as String: account,
                                   kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
                                   kSecValueData as String: Data(trimmed.utf8)]
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    func delete() {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: account]
        SecItemDelete(query as CFDictionary)
    }
}

/// Chave da OpenAI (transcrição de áudio).
enum OpenAIKey {
    private static let secret = KeychainSecret(service: "com.bsllight.bslcrm.openai")
    static var isSet: Bool { secret.isSet }
    static func load() -> String? { secret.load() }
    @discardableResult static func save(_ key: String) -> Bool { secret.save(key) }
    static func delete() { secret.delete() }
}

/// Chave da Anthropic (Claude na aba Pedidos).
enum AnthropicKey {
    private static let secret = KeychainSecret(service: "com.bsllight.bslcrm.anthropic")
    static var isSet: Bool { secret.isSet }
    static func load() -> String? { secret.load() }
    @discardableResult static func save(_ key: String) -> Bool { secret.save(key) }
    static func delete() { secret.delete() }
}

/// Transcreve áudios do WhatsApp com a API da OpenAI e guarda o texto no iPad (não transcreve duas vezes).
@MainActor
final class Transcriber: ObservableObject {
    static let shared = Transcriber()

    /// id da mensagem → texto
    @Published private(set) var texts: [String: String] = [:]
    @Published private(set) var working: Set<String> = []

    private let cacheURL: URL

    private init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let base = support.appendingPathComponent("BSLCRM", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        cacheURL = base.appendingPathComponent("transcricoes.json")
        if let data = try? Data(contentsOf: cacheURL),
           let saved = try? JSONDecoder().decode([String: String].self, from: data) {
            texts = saved
        }
    }

    struct TranscribeError: LocalizedError {
        let message: String
        /// Chave recusada ou sem saldo: não adianta tentar os outros áudios agora.
        var stopsAll = false
        var errorDescription: String? { message }
    }

    /// Transcrições em andamento: o mesmo áudio pedido duas vezes (automático e botão) vai uma vez só.
    private var inflight: [String: Task<String, Error>] = [:]

    func transcribe(messageId: String, whatsapp: WhatsAppController) async throws -> String {
        if let text = texts[messageId] { return text }
        if let running = inflight[messageId] { return try await running.value }
        guard let key = OpenAIKey.load() else {
            throw TranscribeError(message: "Coloque a chave da OpenAI em Ajustes → Transcrição de áudio.")
        }
        let task = Task { @MainActor () async throws -> String in
            let audio = try await whatsapp.downloadMedia(messageId: messageId)
            var text = try await Self.request(audio: audio.data, mime: audio.mime, key: key, model: "gpt-4o-transcribe")
            if text == nil { text = try await Self.request(audio: audio.data, mime: audio.mime, key: key, model: "whisper-1") }
            let result = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return result.isEmpty ? "(áudio sem fala)" : result
        }
        inflight[messageId] = task
        working.insert(messageId)
        defer {
            inflight[messageId] = nil
            working.remove(messageId)
        }
        let result = try await task.value
        texts[messageId] = result
        save()
        return result
    }

    private func save() {
        if let data = try? JSONEncoder().encode(texts) { try? data.write(to: cacheURL, options: .atomic) }
    }

    /// Envia o áudio para /v1/audio/transcriptions. Devolve nil se o modelo não existir para a conta
    /// (aí tenta o próximo).
    nonisolated private static func request(audio: Data, mime: String, key: String, model: String) async throws -> String? {
        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/audio/transcriptions")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        let boundary = "bsl-\(UUID().uuidString)"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        // "audio/ogg; codecs=opus" → "audio/ogg": o ";" dentro do Content-Type da parte confunde o envio.
        let mime = VoiceNote.baseMime(mime).lowercased()
        let ext = mime.contains("mpeg") ? "mp3" : mime.contains("mp4") || mime.contains("m4a") ? "m4a"
            : mime.contains("wav") ? "wav" : mime.contains("webm") ? "webm" : "ogg"
        var body = Data()
        func field(_ name: String, _ value: String) {
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n".utf8))
        }
        field("model", model)
        field("language", "pt")
        field("response_format", "json")
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"audio.\(ext)\"\r\nContent-Type: \(mime)\r\n\r\n".utf8))
        body.append(audio)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        request.httpBody = body

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        if status == 200, let text = json?["text"] as? String { return text }
        let message = ((json?["error"] as? [String: Any])?["message"] as? String) ?? "erro \(status)"
        if status == 404 || (status == 400 && message.lowercased().contains("model")) { return nil }
        switch status {
        case 401: throw TranscribeError(message: "A chave da OpenAI não foi aceita. Confira em Ajustes → Transcrição de áudio.",
                                        stopsAll: true)
        case 429: throw TranscribeError(message: "A OpenAI recusou por limite ou saldo: \(message)", stopsAll: true)
        default: throw TranscribeError(message: "A OpenAI não transcreveu: \(message)")
        }
    }
}
