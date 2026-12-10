import SwiftUI

/// Salva a conversa aberta nos contatos do WhatsApp como "Nome Segmento" (ex.: "João Igreja").
struct SaveContactView: View {
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var whatsapp: WhatsAppController
    @EnvironmentObject private var toasts: ToastCenter
    let chat: ActiveChat
    let onDone: () -> Void

    /// Mesma ordem do menu de boas-vindas (1 eventos … 7 outros).
    static let segments = ["Eventos", "Publicidade", "Residencial", "Igreja", "Bar", "Revenda", "Outros"]

    @State private var name = ""
    @State private var segment = ""
    @State private var saving = false
    @FocusState private var nameFocused: Bool

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedSegment: String { segment.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var fullName: String { [trimmedName, trimmedSegment].filter { !$0.isEmpty }.joined(separator: " ") }

    var body: some View {
        VStack(alignment: .leading, spacing: sz(12)) {
            Text("Salvar contato").font(.system(size: sz(17), weight: .bold)).foregroundStyle(Theme.text)

            VStack(alignment: .leading, spacing: sz(4)) {
                Text("Nome").font(.system(size: sz(12), weight: .semibold)).foregroundStyle(Theme.muted)
                TextField("Nome do cliente", text: $name)
                    .textInputAutocapitalization(.words)
                    .focused($nameFocused)
                    .padding(.horizontal, sz(10))
                    .frame(height: sz(38))
                    .background(Theme.panelRaised)
                    .clipShape(RoundedRectangle(cornerRadius: sz(8)))
            }

            VStack(alignment: .leading, spacing: sz(6)) {
                Text("Segmento").font(.system(size: sz(12), weight: .semibold)).foregroundStyle(Theme.muted)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: sz(96)), spacing: sz(6))], spacing: sz(6)) {
                    ForEach(Self.segments, id: \.self) { option in
                        Button { segment = segment == option ? "" : option } label: {
                            Text(option)
                                .font(.system(size: sz(13), weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .frame(height: sz(32))
                                .foregroundStyle(segment == option ? .white : Theme.text)
                                .background(segment == option ? Theme.red : Theme.panelRaised)
                                .clipShape(RoundedRectangle(cornerRadius: sz(8)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                TextField("Outro segmento", text: $segment)
                    .textInputAutocapitalization(.words)
                    .padding(.horizontal, sz(10))
                    .frame(height: sz(34))
                    .background(Theme.panelRaised)
                    .clipShape(RoundedRectangle(cornerRadius: sz(8)))
            }

            HStack(spacing: sz(6)) {
                Image(systemName: "person.crop.circle.badge.checkmark").foregroundStyle(Theme.red)
                Text(fullName.isEmpty ? "—" : fullName)
                    .font(.system(size: sz(15), weight: .bold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
            }
            .padding(.top, sz(2))

            Button {
                save()
            } label: {
                HStack {
                    if saving { ProgressView().tint(.white) }
                    Text(saving ? "Salvando…" : "Salvar no WhatsApp")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(RedButtonStyle())
            .disabled(trimmedName.isEmpty || saving)
            .opacity(trimmedName.isEmpty ? 0.5 : 1)

            Text("Também vai para a agenda do celular, se a sincronização de contatos do WhatsApp estiver ligada.")
                .font(.system(size: sz(11)))
                .foregroundStyle(Theme.muted)
        }
        .padding(sz(16))
        .background(Theme.panel)
        .onAppear(perform: prefill)
    }

    private func prefill() {
        segment = store.segment(forKeys: chat.keys) ?? ""
        var base = chat.name
        if !segment.isEmpty, base.hasSuffix(" " + segment) { base = String(base.dropLast(segment.count + 1)) }
        // Nome que é só número ou tem cara de empresa/emoji: deixa em branco para digitar.
        let letters = base.filter(\.isLetter)
        if letters.count >= 2, !base.hasPrefix("+") {
            name = base.split(separator: " ").first.map(String.init) ?? base
        } else {
            name = ""
            nameFocused = true
        }
    }

    private func save() {
        let first = trimmedName, seg = trimmedSegment, full = fullName
        saving = true
        Task {
            do {
                try await whatsapp.saveContact(chatId: chat.id, name: first, surname: seg.isEmpty ? nil : seg)
                store.saveContactInfo(chat: chat, fullName: full, segment: seg.isEmpty ? nil : seg)
                EventLog.shared.record(.contactSaved, chat: chat, title: seg.isEmpty ? nil : seg)
                toasts.show("Contato salvo como \"\(full)\".")
                onDone()
            } catch {
                toasts.show("Não salvou: \(error.localizedDescription)", error: true)
            }
            saving = false
        }
    }
}
