import Foundation
import Combine

/// CNPJ: acha nos textos e confere os dígitos (aceita o CNPJ numérico e o novo alfanumérico).
enum CNPJ {
    /// "12.345.678/0001-95" a partir de 14 caracteres.
    static func format(_ raw: String) -> String {
        let c = Array(raw)
        guard c.count == 14 else { return raw }
        return "\(String(c[0..<2])).\(String(c[2..<5])).\(String(c[5..<8]))/\(String(c[8..<12]))-\(String(c[12..<14]))"
    }

    static func isValid(_ raw: String) -> Bool {
        let chars = Array(raw.uppercased())
        guard chars.count == 14, chars[12].isNumber, chars[13].isNumber,
              chars.allSatisfy({ $0.isASCII && ($0.isNumber || $0.isLetter) }),
              Set(chars).count > 1 else { return false }
        let values = chars.map { Int($0.asciiValue ?? 48) - 48 }
        func digit(_ count: Int) -> Int {
            var weight = count - 7
            var sum = 0
            for i in 0..<count {
                sum += values[i] * weight
                weight = weight == 2 ? 9 : weight - 1
            }
            let rest = sum % 11
            return rest < 2 ? 0 : 11 - rest
        }
        return digit(12) == values[12] && digit(13) == values[13]
    }

    /// CNPJs válidos no texto, na ordem em que aparecem.
    static func find(in text: String) -> [String] {
        let pattern = "(?<![A-Za-z0-9])[A-Za-z0-9]{2}\\.?[A-Za-z0-9]{3}\\.?[A-Za-z0-9]{3}/?[A-Za-z0-9]{4}-?[0-9]{2}(?![A-Za-z0-9])"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        var found: [String] = []
        for match in regex.matches(in: text, range: range) {
            guard let r = Range(match.range, in: text) else { continue }
            let raw = text[r].filter { $0.isNumber || $0.isLetter }.uppercased()
            // Só número ou com pontuação de CNPJ: evita pegar palavras comuns de 14 letras.
            guard raw.contains(where: \.isNumber), raw.filter(\.isNumber).count >= 6 else { continue }
            if isValid(raw), !found.contains(raw) { found.append(raw) }
        }
        return found
    }
}

/// O que interessa da conversa aberta: áudios recebidos (para transcrever) e CNPJs enviados.
@MainActor
final class ChatInsights: ObservableObject {
    static let shared = ChatInsights()
    @Published private(set) var audios: [WhatsAppController.ChatMessage] = []
    @Published private(set) var cnpjs: [String] = []
    @Published private(set) var chatId: String?

    private weak var whatsapp: WhatsAppController?
    private var subscriptions: Set<AnyCancellable> = []
    private var loadTask: Task<Void, Never>?

    func attach(_ whatsapp: WhatsAppController) {
        guard self.whatsapp == nil else { return }
        self.whatsapp = whatsapp
        whatsapp.$activeChat
            .map { $0?.id }
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] id in self?.reload(chatId: id, delay: 0.4) }
            .store(in: &subscriptions)
        whatsapp.messages
            .receive(on: RunLoop.main)
            .sink { [weak self] event in
                guard let self, let current = self.chatId,
                      ChatKey.normalize(event.chatId) == ChatKey.normalize(current) else { return }
                self.reload(chatId: current, delay: 1.0)
            }
            .store(in: &subscriptions)
    }

    private func reload(chatId: String?, delay: Double) {
        loadTask?.cancel()
        if chatId != self.chatId {
            self.chatId = chatId
            audios = []
            cnpjs = []
        }
        guard let chatId, let whatsapp else { return }
        loadTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled,
                  let messages = try? await whatsapp.recentMessages(chatId: chatId, count: 60),
                  !Task.isCancelled, self.chatId == chatId else { return }
            audios = Array(messages.filter { $0.isAudio && !$0.fromMe }.suffix(10).reversed())
            var found: [String] = []
            for message in messages.reversed() where !message.text.isEmpty {
                for cnpj in CNPJ.find(in: message.text) where !found.contains(cnpj) { found.append(cnpj) }
            }
            cnpjs = Array(found.prefix(3))
        }
    }
}
