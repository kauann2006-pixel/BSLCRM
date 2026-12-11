import Foundation
import Combine

/// Salva sozinho, nos contatos do WhatsApp, quem manda mensagem e ainda não está salvo.
/// Nome: o primeiro nome do perfil do WhatsApp + o segmento (se já escolhido) ou o sufixo dos Ajustes.
/// Sem nome no perfil, não salva (tenta na próxima mensagem).
/// Desliga em Ajustes → Contatos.
@MainActor
final class ContactAutoSaver {
    static let shared = ContactAutoSaver()

    static let enabledKey = "bsl.autoSaveContacts"
    static let suffixKey = "bsl.autoSaveSuffix"
    private static let doneKey = "bsl.autoSavedKeys"

    private weak var store: DataStore?
    private weak var whatsapp: WhatsAppController?
    private var subscription: AnyCancellable?
    private var queue: [WhatsAppController.NewLead] = []
    private var working = false
    private var done: Set<String>

    private init() {
        done = Set(UserDefaults.standard.stringArray(forKey: Self.doneKey) ?? [])
    }

    static var isEnabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

    func attach(store: DataStore, whatsapp: WhatsAppController) {
        self.store = store
        self.whatsapp = whatsapp
        guard subscription == nil else { return }
        subscription = whatsapp.newLeads.receive(on: RunLoop.main).sink { [weak self] lead in
            self?.enqueue(lead)
        }
    }

    @discardableResult
    private func enqueue(_ lead: WhatsAppController.NewLead) -> Bool {
        guard Self.isEnabled else { return false }
        let chat = lead.chat
        let key = chat.keys.first ?? chat.storageId
        guard !queue.contains(where: { $0.chat.keys.first == key }) else { return false }
        guard !chat.keys.contains(where: done.contains) else { return false }
        queue.append(lead)
        processNext()
        return true
    }

    /// Um por vez, com uma pausa entre eles (vários leads chegando juntos não viram rajada).
    private func processNext() {
        guard !working, !queue.isEmpty, let whatsapp, let store else { return }
        working = true
        let lead = queue.removeFirst()
        Task { @MainActor in
            defer {
                working = false
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    self.processNext()
                }
            }
            let chat = lead.chat
            var found = Self.firstName(from: lead.pushname)
            if found == nil {
                // O nome do perfil às vezes chega uns segundos depois da mensagem.
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                found = Self.firstName(from: await whatsapp.profileName(chatId: chat.id))
            }
            // Sem nome não salva (nada de "Cliente"): tenta de novo na próxima mensagem dessa pessoa.
            guard let first = found ?? Self.firstName(from: chat.name) else { return }
            let segment = store.segment(forKeys: chat.keys)

            if await whatsapp.isMyContact(chatId: chat.id) { markDone(chat); return }
            let suffix = UserDefaults.standard.string(forKey: Self.suffixKey)?
                .trimmingCharacters(in: .whitespaces) ?? ""
            let surname = segment ?? (suffix.isEmpty ? nil : suffix)
            do {
                try await whatsapp.saveContact(chatId: chat.id, name: first, surname: surname)
                let full = [first, surname].compactMap { $0 }.joined(separator: " ")
                store.saveContactInfo(chat: chat, fullName: full, segment: segment)
                EventLog.shared.record(.contactSaved, chat: chat, title: segment)
                markDone(chat)
            } catch {
                // Não conseguiu agora (WhatsApp carregando etc.): tenta de novo na próxima mensagem.
            }
        }
    }

    private func markDone(_ chat: ActiveChat) {
        var list = UserDefaults.standard.stringArray(forKey: Self.doneKey) ?? []
        for key in chat.keys where done.insert(key).inserted { list.append(key) }
        if list.count > 20_000 { list.removeFirst(list.count - 20_000) }
        UserDefaults.standard.set(list, forKey: Self.doneKey)
    }

    private static let titles: Set<String> = ["dr", "dra", "sr", "sra", "srta", "pr", "pra", "pastor", "pastora"]

    /// Primeiro nome: a primeira palavra com 2 letras ou mais e sem número, só com as letras
    /// ("~João." → "João", "🌸Ana Paula" → "Ana", "Dr. Pedro" → "Pedro"; "+55 49…" → nil).
    static func firstName(from text: String) -> String? {
        let words = text.split(whereSeparator: { $0.isWhitespace })
        for word in words.prefix(4) where !word.contains(where: \.isNumber) {
            let letters = word.filter(\.isLetter)
            guard letters.count >= 2, !titles.contains(letters.lowercased()) else { continue }
            return letters.prefix(1).uppercased() + letters.dropFirst().lowercased()
        }
        return nil
    }
}
