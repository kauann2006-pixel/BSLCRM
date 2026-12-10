import Foundation
import Combine

/// Salva sozinho, nos contatos do WhatsApp, quem manda mensagem e ainda não está salvo.
/// Nome: o primeiro nome do perfil do WhatsApp + o segmento (se já escolhido) ou o sufixo dos Ajustes.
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

    private func enqueue(_ lead: WhatsAppController.NewLead) {
        guard Self.isEnabled else { return }
        let key = lead.chat.keys.first ?? lead.chat.storageId
        guard !done.contains(key), !queue.contains(where: { $0.chat.keys.first == key }) else { return }
        queue.append(lead)
        processNext()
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
            let key = chat.keys.first ?? chat.storageId
            if await whatsapp.isMyContact(chatId: chat.id) { markDone(key); return }
            let first = Self.firstName(from: lead.pushname) ?? Self.firstName(from: chat.name) ?? "Cliente"
            let suffix = UserDefaults.standard.string(forKey: Self.suffixKey)?
                .trimmingCharacters(in: .whitespaces) ?? ""
            let segment = store.segment(forKeys: chat.keys)
            let surname = segment ?? (suffix.isEmpty ? nil : suffix)
            do {
                try await whatsapp.saveContact(chatId: chat.id, name: first, surname: surname)
                let full = [first, surname].compactMap { $0 }.joined(separator: " ")
                store.saveContactInfo(chat: chat, fullName: full, segment: segment)
                EventLog.shared.record(.contactSaved, chat: chat, title: segment)
                markDone(key)
            } catch {
                // Não conseguiu agora (WhatsApp carregando etc.): tenta de novo na próxima mensagem.
            }
        }
    }

    private func markDone(_ key: String) {
        done.insert(key)
        var list = UserDefaults.standard.stringArray(forKey: Self.doneKey) ?? []
        list.append(key)
        if list.count > 20_000 { list.removeFirst(list.count - 20_000) }
        UserDefaults.standard.set(list, forKey: Self.doneKey)
    }

    /// Primeiro nome de verdade: só letras, 2 ou mais, sem número, emoji ou cara de empresa.
    static func firstName(from text: String) -> String? {
        let words = text.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" })
        guard let word = words.first else { return nil }
        let letters = word.filter(\.isLetter)
        guard letters.count >= 2, letters.count == word.count else { return nil }
        return letters.prefix(1).uppercased() + letters.dropFirst().lowercased()
    }
}
