import SwiftUI

/// Lista rápida de respostas para enviar na conversa aberta.
struct ReplyPickerView: View {
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var runner: ReplyRunner
    let chat: ActiveChat
    let dismiss: () -> Void
    @State private var search = ""
    @State private var categoryId: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                TextField("Buscar resposta…", text: $search)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
            }
            .padding(10)
            .background(Theme.panelRaised)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .padding(12)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    chip(nil, name: "Todas", color: "#ff3345")
                    ForEach(store.data.categories) { category in
                        chip(category.id, name: category.name, color: category.colorHex)
                    }
                }
                .padding(.horizontal, 12)
            }
            .padding(.bottom, 8)

            List {
                ForEach(filtered) { reply in
                    Button {
                        runner.run(reply, on: chat)
                        dismiss()
                    } label: {
                        ReplyRow(reply: reply)
                    }
                    .listRowBackground(Theme.panel)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .background(Theme.panel)
    }

    private var filtered: [QuickReply] {
        store.data.replies.filter { reply in
            (categoryId == nil || reply.categoryId == categoryId) &&
            (search.isEmpty || reply.title.localizedCaseInsensitiveContains(search) ||
             reply.steps.contains { $0.text?.localizedCaseInsensitiveContains(search) ?? false })
        }
    }

    private func chip(_ id: String?, name: String, color: String) -> some View {
        let selected = categoryId == id
        return Button {
            categoryId = id
        } label: {
            HStack(spacing: 5) {
                ColorDot(hex: color, size: 8)
                Text(name).lineLimit(1)
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(selected ? .white : Theme.text)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(selected ? AnyShapeStyle(Theme.redGradient) : AnyShapeStyle(Theme.panelRaised))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Linha de uma resposta: título, categoria e ícones dos passos.
struct ReplyRow: View {
    @EnvironmentObject private var store: DataStore
    let reply: QuickReply

    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(hex: store.category(id: reply.categoryId)?.colorHex ?? "#555555"))
                .frame(width: 4, height: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(reply.title.isEmpty ? "Sem título" : reply.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                Text(preview)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
            Spacer()
            HStack(spacing: 4) {
                ForEach(Array(reply.steps.prefix(5).enumerated()), id: \.offset) { _, step in
                    Image(systemName: step.kind.symbol)
                        .font(.system(size: 11))
                        .foregroundStyle(step.kind.sendsMessage ? Theme.red : Theme.muted)
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private var preview: String {
        if let text = reply.steps.first(where: { $0.kind == .text })?.text, !text.isEmpty {
            return text.replacingOccurrences(of: "\n", with: " ")
        }
        return reply.steps.map(\.kind.title).joined(separator: " → ")
    }
}
