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
    private var readySubscription: AnyCancellable?
    private var renamed: Set<String> = []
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
        // WhatsApp pronto: corrige quem ficou salvo como "Cliente" por versões anteriores.
        // Uma vez por abertura do app, 1 min depois (para não pesar enquanto o WhatsApp sincroniza).
        readySubscription = whatsapp.$isReady.removeDuplicates().filter { $0 }.first()
            .delay(for: .seconds(60), scheduler: RunLoop.main)
            .sink { [weak self] _ in Task { await self?.repairNames() } }
    }

    /// Procura contatos que o app salvou como "Cliente…" e põe o nome do perfil. Devolve quantos entraram na fila.
    @discardableResult
    func repairNames() async -> Int {
        guard Self.isEnabled, let whatsapp else { return 0 }
        var count = 0
        for lead in await whatsapp.autoNamedContacts() where enqueue(lead) { count += 1 }
        return count
    }

    @discardableResult
    private func enqueue(_ lead: WhatsAppController.NewLead) -> Bool {
        guard Self.isEnabled else { return false }
        let chat = lead.chat
        let key = chat.keys.first ?? chat.storageId
        guard !queue.contains(where: { $0.chat.keys.first == key }) else { return false }
        if lead.savedAs != nil {
            // Só corrige quem o próprio app salvou (não mexe em contato que você salvou como "Cliente").
            guard chat.keys.contains(where: done.contains), !renamed.contains(key) else { return false }
        } else {
            guard !chat.keys.contains(where: done.contains) else { return false }
        }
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
            let key = chat.keys.first ?? chat.storageId
            var found = Self.firstName(from: lead.pushname)
            if found == nil {
                // O nome do perfil às vezes chega uns segundos depois da mensagem.
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                found = Self.firstName(from: await whatsapp.profileName(chatId: chat.id))
            }
            // Sem nome não salva (nada de "Cliente"): tenta de novo na próxima mensagem dessa pessoa.
            guard let first = found ?? Self.firstName(from: chat.name) else { return }
            let segment = store.segment(forKeys: chat.keys)

            if let savedAs = lead.savedAs {
                let surname = segment ?? Self.surname(fromSaved: savedAs)
                do {
                    try await whatsapp.saveContact(chatId: chat.id, name: first, surname: surname)
                    let full = [first, surname].compactMap { $0 }.joined(separator: " ")
                    store.saveContactInfo(chat: chat, fullName: full, segment: segment)
                    renamed.insert(key)
                } catch {}
                return
            }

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

    /// "Cliente Igreja" → "Igreja"; "Cliente" → nil.
    static func surname(fromSaved saved: String) -> String? {
        let rest = saved.split(separator: " ", maxSplits: 1).dropFirst().first
            .map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        return rest.isEmpty ? nil : rest
    }

    /// Primeiro nome: a primeira palavra com 2 letras ou mais e sem número, só com as letras
    /// ("~João." → "João", "🌸Ana Paula" → "Ana", "Loja 2000" → "Loja"; "+55 49…" → nil).
    private static let titles: Set<String> = ["dr", "dra", "sr", "sra", "srta", "pr", "pra", "pastor", "pastora"]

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
