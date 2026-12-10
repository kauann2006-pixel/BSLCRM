import SwiftUI

/// Aba Respostas: organizar categorias e respostas rápidas.
struct QuickRepliesView: View {
    @EnvironmentObject private var store: DataStore
    @State private var categoryId: String?
    @State private var search = ""
    @State private var editing: QuickReply?
    @State private var editingCategory: ReplyCategory?

    var body: some View {
        HStack(spacing: 0) {
            categoryList
                .frame(width: sz(260))
                .background(Theme.panel)
                .overlay(alignment: .trailing) { Rectangle().fill(Theme.line).frame(width: sz(1)) }
            replyList
        }
        .sheet(item: $editing) { reply in
            ReplyEditorView(reply: reply)
        }
        .sheet(item: $editingCategory) { category in
            CategoryEditor(category: category)
        }
    }

    private var categoryList: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Categorias").font(.system(size: sz(20), weight: .bold)).foregroundStyle(Theme.text)
                Spacer()
                Button {
                    editingCategory = ReplyCategory(id: UUID().uuidString, name: "", colorHex: Theme.palette.randomElement()!)
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(DarkButtonStyle(compact: true))
            }
            .padding(sz(16))
            ScrollView {
                VStack(spacing: sz(4)) {
                    categoryRow(nil, name: "Todas", color: "#ff3345", count: store.data.replies.count)
                    ForEach(store.data.categories) { category in
                        categoryRow(category.id, name: category.name, color: category.colorHex,
                                    count: store.data.replies.filter { $0.categoryId == category.id }.count)
                            .contextMenu {
                                Button { editingCategory = category } label: { Label("Editar", systemImage: "pencil") }
                                Button(role: .destructive) {
                                    store.data.categories.removeAll { $0.id == category.id }
                                    if categoryId == category.id { categoryId = nil }
                                } label: { Label("Apagar categoria", systemImage: "trash") }
                            }
                    }
                }
                .padding(.horizontal, sz(10))
            }
        }
    }

    private func categoryRow(_ id: String?, name: String, color: String, count: Int) -> some View {
        let selected = categoryId == id
        return Button {
            categoryId = id
        } label: {
            HStack(spacing: sz(10)) {
                ColorDot(hex: color, size: 10)
                Text(name).lineLimit(1)
                Spacer()
                Text("\(count)").font(.system(size: sz(12), weight: .bold)).foregroundStyle(selected ? .white : Theme.muted)
            }
            .font(.system(size: sz(15), weight: .medium))
            .foregroundStyle(selected ? .white : Theme.text)
            .padding(.horizontal, sz(12))
            .padding(.vertical, sz(10))
            .background(RoundedRectangle(cornerRadius: sz(10)).fill(selected ? AnyShapeStyle(Theme.redGradient) : AnyShapeStyle(Color.clear)))
        }
        .buttonStyle(.plain)
    }

    private var replyList: some View {
        VStack(spacing: 0) {
            HStack(spacing: sz(10)) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                    TextField("Buscar resposta…", text: $search)
                }
                .padding(sz(10))
                .background(Theme.panelRaised)
                .clipShape(RoundedRectangle(cornerRadius: sz(10)))
                Button {
                    editing = QuickReply(title: "", categoryId: categoryId, steps: [ReplyStep(kind: .text)])
                } label: {
                    Label("Nova resposta", systemImage: "plus")
                }
                .buttonStyle(RedButtonStyle())
            }
            .padding(sz(16))

            List {
                ForEach(filtered) { reply in
                    Button { editing = reply } label: { ReplyRow(reply: reply) }
                        .listRowBackground(Theme.background)
                        .swipeActions {
                            Button(role: .destructive) { store.deleteReply(id: reply.id) } label: { Label("Apagar", systemImage: "trash") }
                        }
                        .contextMenu {
                            Button {
                                var copy = reply
                                copy.id = UUID().uuidString
                                copy.title += " (cópia)"
                                store.upsert(copy)
                            } label: { Label("Duplicar", systemImage: "plus.square.on.square") }
                            Button(role: .destructive) { store.deleteReply(id: reply.id) } label: { Label("Apagar", systemImage: "trash") }
                        }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .overlay {
                if filtered.isEmpty {
                    Text("Nenhuma resposta aqui ainda.").foregroundStyle(Theme.muted)
                }
            }
        }
    }

    private var filtered: [QuickReply] {
        store.data.replies.filter { reply in
            (categoryId == nil || reply.categoryId == categoryId) &&
            (search.isEmpty || reply.title.localizedCaseInsensitiveContains(search))
        }
    }
}

private struct CategoryEditor: View {
    @EnvironmentObject private var store: DataStore
    @Environment(\.dismiss) private var dismiss
    @State var category: ReplyCategory

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome da categoria", text: $category.name)
                ColorPicker("Cor", selection: Binding(get: { Color(hex: category.colorHex) },
                                                     set: { category.colorHex = $0.hexString }), supportsOpacity: false)
            }
            .navigationTitle("Categoria")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        if let i = store.data.categories.firstIndex(where: { $0.id == category.id }) {
                            store.data.categories[i] = category
                        } else {
                            store.data.categories.append(category)
                        }
                        dismiss()
                    }
                    .disabled(category.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
