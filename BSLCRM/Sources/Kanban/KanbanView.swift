import SwiftUI

/// Aba Kanban: colunas com as conversas (cartões). Arraste para mover; toque para abrir no WhatsApp.
struct KanbanView: View {
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var whatsapp: WhatsAppController
    @EnvironmentObject private var toasts: ToastCenter
    @State private var search = ""
    @State private var editingColumn: KanbanColumn?
    @State private var hideEmpty = false
    /// Mostra só os clientes deste segmento (nil = todos).
    @State private var segmentFilter: String?

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: sz(14)) {
                    ForEach(visibleColumns) { column in
                        KanbanColumnView(column: column, search: search, segment: segmentFilter, onEdit: { editingColumn = column })
                    }
                    Button {
                        editingColumn = KanbanColumn(id: UUID().uuidString, name: "",
                                                     colorHex: Theme.palette.randomElement()!, cards: [])
                    } label: {
                        Label("Nova coluna", systemImage: "plus")
                            .frame(width: sz(220), height: sz(54))
                    }
                    .buttonStyle(DarkButtonStyle())
                }
                .padding(sz(16))
            }
        }
        .sheet(item: $editingColumn) { column in
            ColumnEditor(column: column)
        }
    }

    /// Liga cada coluna sem etiqueta à etiqueta do WhatsApp com o mesmo nome (sem criar nenhuma).
    private func linkLabelsByName() {
        Task {
            do {
                let labels = try await whatsapp.listLabels()
                guard !labels.isEmpty else {
                    toasts.show("Nenhuma etiqueta no WhatsApp (etiquetas só existem no WhatsApp Business).", error: true)
                    return
                }
                let simple: (String) -> String = {
                    $0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
                        .trimmingCharacters(in: .whitespaces)
                }
                var linked = 0
                var columns = store.data.columns
                for i in columns.indices where columns[i].labelId == nil {
                    if let label = labels.first(where: { simple($0.name) == simple(columns[i].name) }) {
                        columns[i].labelId = label.id
                        linked += 1
                    }
                }
                store.data.columns = columns
                toasts.show(linked == 0 ? "Nenhuma coluna nova com etiqueta de mesmo nome."
                                        : "\(linked) coluna(s) ligada(s) às etiquetas.")
            } catch {
                toasts.show(error.localizedDescription, error: true)
            }
        }
    }

    /// Segmentos do menu de boas-vindas + os que já foram usados ao salvar contatos.
    private var segmentOptions: [String] {
        var options = SaveContactView.segments
        for value in Set((store.data.segments ?? [:]).values).sorted() where !options.contains(value) { options.append(value) }
        return options
    }

    private var visibleColumns: [KanbanColumn] {
        guard hideEmpty || segmentFilter != nil else { return store.data.columns }
        let segments = store.data.segments ?? [:]
        return store.data.columns.filter { column in
            if let segmentFilter { return column.cards.contains { segments[$0.key] == segmentFilter } }
            return !column.cards.isEmpty
        }
    }

    private var header: some View {
        HStack(spacing: sz(12)) {
            Text("Kanban").font(.system(size: sz(26), weight: .heavy)).foregroundStyle(Theme.text)
            Text("\(store.data.columns.reduce(0) { $0 + $1.cards.count }) conversas")
                .font(.system(size: sz(13), weight: .semibold))
                .foregroundStyle(Theme.muted)
            Spacer()
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                TextField("Buscar nome ou número…", text: $search)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                if !search.isEmpty {
                    Button { search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.muted) }
                        .buttonStyle(.plain)
                }
            }
            .padding(sz(10))
            .frame(width: sz(320))
            .background(Theme.panelRaised)
            .clipShape(RoundedRectangle(cornerRadius: sz(10)))
            Menu {
                Button { segmentFilter = nil } label: {
                    if segmentFilter == nil { Label("Todos os segmentos", systemImage: "checkmark") } else { Text("Todos os segmentos") }
                }
                Divider()
                ForEach(segmentOptions, id: \.self) { option in
                    Button { segmentFilter = option } label: {
                        if segmentFilter == option { Label(option, systemImage: "checkmark") } else { Text(option) }
                    }
                }
            } label: {
                Label(segmentFilter ?? "Segmento", systemImage: "line.3.horizontal.decrease.circle")
                    .font(.system(size: sz(14), weight: .semibold))
            }
            .buttonStyle(.bordered)
            .tint(segmentFilter == nil ? nil : Theme.red)
            Toggle("Ocultar vazias", isOn: $hideEmpty)
                .toggleStyle(.button)
                .buttonStyle(.bordered)
            Menu {
                Button { linkLabelsByName() } label: {
                    Label("Ligar colunas às etiquetas de mesmo nome", systemImage: "tag")
                }
                Text("Cada coluna também pode ter a etiqueta escolhida em Editar coluna.")
            } label: {
                Image(systemName: "tag").font(.system(size: sz(16), weight: .semibold))
            }
            .buttonStyle(.bordered)
        }
        .padding(.horizontal, sz(16))
        .padding(.vertical, sz(12))
        .background(Theme.panel)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: sz(1)) }
    }
}

private struct KanbanColumnView: View {
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var whatsapp: WhatsAppController
    @EnvironmentObject private var navigation: AppNavigation
    @EnvironmentObject private var toasts: ToastCenter
    let column: KanbanColumn
    let search: String
    let segment: String?
    let onEdit: () -> Void
    @State private var isTargeted = false
    @State private var limit = 200

    var body: some View {
        let cards = filteredCards
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: sz(8)) {
                ColorDot(hex: column.colorHex, size: 10)
                Text(column.name).font(.system(size: sz(15), weight: .bold)).foregroundStyle(Theme.text).lineLimit(1)
                if column.labelId != nil {
                    Image(systemName: "tag.fill").font(.system(size: sz(10))).foregroundStyle(Theme.muted)
                        .help("Ligada a uma etiqueta do WhatsApp")
                }
                Spacer()
                let sum = total(cards)
                if sum > 0 {
                    Text(Money.format(sum, compact: true))
                        .font(.system(size: sz(12), weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.text)
                        .help("Soma dos orçamentos enviados")
                }
                Text("\(segment == nil && search.isEmpty ? column.cards.count : cards.count)")
                    .font(.system(size: sz(12), weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, sz(8))
                    .padding(.vertical, sz(3))
                    .background(Color(hex: column.colorHex).opacity(0.85))
                    .clipShape(Capsule())
                Menu {
                    Button(action: onEdit) { Label("Editar coluna (nome, cor, etiqueta)", systemImage: "pencil") }
                    Button { moveColumn(-1) } label: { Label("Mover para a esquerda", systemImage: "arrow.left") }
                    Button { moveColumn(1) } label: { Label("Mover para a direita", systemImage: "arrow.right") }
                    Button(role: .destructive) {
                        store.data.columns.removeAll { $0.id == column.id }
                    } label: { Label("Apagar coluna", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis").foregroundStyle(Theme.muted).frame(width: sz(28), height: sz(28))
                }
            }
            .padding(sz(12))
            .overlay(alignment: .top) { Rectangle().fill(Color(hex: column.colorHex)).frame(height: sz(3)) }

            ScrollView {
                LazyVStack(spacing: sz(8)) {
                    ForEach(cards.prefix(limit)) { card in
                        KanbanCardView(card: card, columnId: column.id)
                            .onTapGesture { open(card) }
                            .draggable(card.key + "|" + column.id)
                            .contextMenu { cardMenu(card) }
                    }
                    if cards.count > limit {
                        Button("Mostrar mais (\(cards.count - limit))") { limit += 300 }
                            .buttonStyle(DarkButtonStyle(compact: true))
                            .padding(.vertical, sz(6))
                    }
                    if cards.isEmpty {
                        Text(search.isEmpty ? "Arraste conversas para cá" : "Nada encontrado")
                            .font(.system(size: sz(13)))
                            .foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity, minHeight: sz(80))
                    }
                }
                .padding(.horizontal, sz(10))
                .padding(.bottom, sz(12))
            }
        }
        .frame(width: sz(290))
        .background(Theme.panel)
        .clipShape(RoundedRectangle(cornerRadius: sz(14), style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: sz(14), style: .continuous)
            .stroke(isTargeted ? Theme.red : Theme.line, lineWidth: isTargeted ? 2 : 1))
        .dropDestination(for: String.self) { items, _ in
            for item in items {
                let parts = item.split(separator: "|", maxSplits: 1).map(String.init)
                guard parts.count == 2 else { continue }
                store.move(cardKey: parts[0], from: parts[1], to: column.id)
            }
            return true
        } isTargeted: { isTargeted = $0 }
    }

    private var filteredCards: [KanbanCard] {
        var cards = column.cards
        if let segment {
            let segments = store.data.segments ?? [:]
            cards = cards.filter { segments[$0.key] == segment }
        }
        guard !search.isEmpty else { return cards }
        let digits = search.filter(\.isNumber)
        return cards.filter { card in
            card.name.localizedCaseInsensitiveContains(search) || (!digits.isEmpty && card.key.contains(digits))
        }
    }

    /// Soma dos orçamentos enviados aos clientes da coluna (com os filtros aplicados).
    private func total(_ cards: [KanbanCard]) -> Double {
        guard let quotes = store.data.quotes, !quotes.isEmpty else { return 0 }
        return cards.reduce(0) { $0 + (quotes[$1.key]?.value ?? 0) }
    }

    @ViewBuilder
    private func cardMenu(_ card: KanbanCard) -> some View {
        Button { open(card) } label: { Label("Abrir no WhatsApp", systemImage: "message") }
        Menu {
            ForEach(store.data.columns.filter { $0.id != column.id }) { target in
                Button(target.name) { store.move(cardKey: card.key, from: column.id, to: target.id) }
            }
        } label: { Label("Mover para…", systemImage: "arrow.right.square") }
        Button(role: .destructive) {
            store.removeCard(key: card.key, fromColumn: column.id)
        } label: { Label("Tirar desta coluna", systemImage: "trash") }
    }

    private func moveColumn(_ offset: Int) {
        guard let i = store.data.columns.firstIndex(where: { $0.id == column.id }) else { return }
        let j = i + offset
        guard store.data.columns.indices.contains(j) else { return }
        store.data.columns.swapAt(i, j)
    }

    private func open(_ card: KanbanCard) {
        navigation.section = .whatsapp
        Task {
            do {
                try await whatsapp.openChat(id: card.id)
            } catch {
                toasts.show(error.localizedDescription, error: true)
            }
        }
    }
}

private struct KanbanCardView: View {
    @EnvironmentObject private var store: DataStore
    let card: KanbanCard
    let columnId: String

    var body: some View {
        HStack(spacing: sz(10)) {
            Text(initials)
                .font(.system(size: sz(13), weight: .bold))
                .foregroundStyle(.white)
                .frame(width: sz(34), height: sz(34))
                .background(Circle().fill(Theme.redGradient))
            VStack(alignment: .leading, spacing: sz(2)) {
                Text(card.name).font(.system(size: sz(14), weight: .semibold)).foregroundStyle(Theme.text).lineLimit(1)
                HStack(spacing: sz(4)) {
                    Text(displayNumber).font(.system(size: sz(11), design: .monospaced)).foregroundStyle(Theme.muted)
                    if store.note(forKeys: [card.key]) != nil {
                        Image(systemName: "note.text").font(.system(size: sz(10))).foregroundStyle(Theme.red)
                    }
                }
                let quote = store.data.quotes?[card.key]
                let segment = store.data.segments?[card.key]
                if quote != nil || segment != nil {
                    HStack(spacing: sz(5)) {
                        if let quote {
                            Text(Money.format(quote.value))
                                .font(.system(size: sz(11.5), weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.text)
                            if let model = quote.model {
                                Text(model).font(.system(size: sz(10.5))).foregroundStyle(Theme.muted).lineLimit(1)
                            }
                        }
                        if let segment {
                            Text(segment)
                                .font(.system(size: sz(10), weight: .bold))
                                .foregroundStyle(Theme.red)
                                .padding(.horizontal, sz(5))
                                .background(Theme.red.opacity(0.15))
                                .clipShape(Capsule())
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(sz(10))
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: sz(10), style: .continuous))
        .contentShape(Rectangle())
    }

    private var initials: String {
        let letters = card.name.split(separator: " ").prefix(2).compactMap { $0.first(where: \.isLetter) }
        return letters.isEmpty ? "#" : String(letters).uppercased()
    }

    private var displayNumber: String {
        card.id.hasSuffix("@lid") ? "contato" : "+" + card.key
    }
}

private struct ColumnEditor: View {
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var whatsapp: WhatsAppController
    @Environment(\.dismiss) private var dismiss
    @State var column: KanbanColumn
    @State private var labels: [WhatsAppController.WALabel] = []
    @State private var labelsMessage = "Carregando etiquetas…"
    @State private var creating = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome da coluna", text: $column.name)
                Section {
                    Picker("Etiqueta", selection: $column.labelId) {
                        Text("Nenhuma").tag(String?.none)
                        ForEach(labels) { label in
                            Text(label.name).tag(String?.some(label.id))
                        }
                        if let id = column.labelId, !labels.contains(where: { $0.id == id }) {
                            Text("Etiqueta \(id)").tag(String?.some(id))
                        }
                    }
                    if !column.name.trimmingCharacters(in: .whitespaces).isEmpty,
                       !labels.contains(where: { $0.name.caseInsensitiveCompare(column.name) == .orderedSame }) {
                        Button {
                            createLabel()
                        } label: {
                            Label(creating ? "Criando…" : "Criar etiqueta \"\(column.name)\" no WhatsApp", systemImage: "tag.fill")
                        }
                        .disabled(creating)
                    }
                } header: {
                    Text("Etiqueta do WhatsApp")
                } footer: {
                    Text(labels.isEmpty ? labelsMessage
                         : "Quem entrar nesta coluna ganha a etiqueta; quem sair, perde. Vale para o que você mover daqui para a frente.")
                }
                ColorPicker("Cor", selection: Binding(get: { Color(hex: column.colorHex) },
                                                     set: { column.colorHex = $0.hexString }), supportsOpacity: false)
                Section("Cores rápidas") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6)) {
                        ForEach(Theme.palette, id: \.self) { hex in
                            Button { column.colorHex = hex } label: {
                                Circle().fill(Color(hex: hex)).frame(width: sz(30), height: sz(30))
                                    .overlay(Circle().stroke(.white, lineWidth: column.colorHex == hex ? 3 : 0))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .navigationTitle("Coluna")
            .task { await loadLabels() }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        if let i = store.data.columns.firstIndex(where: { $0.id == column.id }) {
                            store.data.columns[i].name = column.name
                            store.data.columns[i].colorHex = column.colorHex
                            store.data.columns[i].labelId = column.labelId
                        } else {
                            store.data.columns.append(column)
                        }
                        dismiss()
                    }
                    .disabled(column.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func loadLabels() async {
        guard whatsapp.isReady else {
            labelsMessage = "Abra o WhatsApp para escolher a etiqueta."
            return
        }
        do {
            labels = try await whatsapp.listLabels()
            if labels.isEmpty { labelsMessage = "Nenhuma etiqueta. Etiquetas só existem no WhatsApp Business." }
        } catch {
            labelsMessage = error.localizedDescription
        }
    }

    private func createLabel() {
        creating = true
        Task {
            do {
                let label = try await whatsapp.createLabel(name: column.name.trimmingCharacters(in: .whitespaces))
                labels.append(label)
                column.labelId = label.id
            } catch {
                labelsMessage = "Não criou: \(error.localizedDescription)"
            }
            creating = false
        }
    }
}
