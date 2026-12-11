import SwiftUI
import UniformTypeIdentifiers

/// Painel fixo do lado direito da conversa: respostas rápidas (um toque envia; o olho edita só
/// para aquele envio; pastas por categoria que abrem e fecham; arrastar muda a ordem),
/// anotação e "Colar orçamento" da conversa aberta.
struct QuickReplyPanel: View {
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var whatsapp: WhatsAppController
    @EnvironmentObject private var runner: ReplyRunner
    @EnvironmentObject private var quote: QuoteController
    @EnvironmentObject private var navigation: AppNavigation
    @EnvironmentObject private var toasts: ToastCenter
    let onCollapse: () -> Void

    enum Filter: Equatable {
        case all, mostUsed, uncategorized
        case category(String)
        case type(StepKind)
    }

    @State private var search = ""
    @State private var filter: Filter = .all
    @State private var editing: QuickReply?
    @State private var deleting: QuickReply?
    @State private var showNote = false
    @State private var showSaveContact = false
    @State private var usage = ReplyUsage.load()
    /// Resposta aberta no olho ("Editar e enviar") e a conversa para onde ela vai.
    @State private var previewing: PreviewTarget?
    /// Resposta sendo arrastada.
    @State private var dragging: String?
    /// Pastas fechadas (ids das categorias, separados por vírgula).
    @AppStorage("bsl.panelFoldersClosed") private var closedFolders = ""

    struct PreviewTarget: Identifiable {
        let reply: QuickReply
        let chat: ActiveChat
        var id: String { reply.id }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if let chat = whatsapp.activeChat {
                chatCard(chat)
                ChatToolsRow()
            }
            searchRow
            filterChips
            Rectangle().fill(Theme.line).frame(height: sz(1))
            replyList
            quoteFooter
        }
        .background(Theme.panel)
        .overlay(alignment: .leading) { Rectangle().fill(Theme.line).frame(width: sz(1)) }
        .sheet(item: $editing) { reply in
            ReplyEditorView(reply: reply)
        }
        .sheet(item: $previewing) { target in
            ReplySendPreview(reply: target.reply, chat: target.chat) {
                usage = ReplyUsage.increment(target.reply.id)
            }
        }
        .confirmationDialog("Apagar resposta rápida?", isPresented: Binding(get: { deleting != nil },
                                                                           set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { reply in
            Button("Apagar \"\(reply.title)\"", role: .destructive) { store.deleteReply(id: reply.id) }
        }
    }

    // MARK: Cabeçalho

    private var header: some View {
        HStack(spacing: sz(8)) {
            Image(systemName: "bolt.fill").foregroundStyle(Theme.red)
            Text("Respostas Rápidas")
                .font(.system(size: sz(16), weight: .bold))
                .foregroundStyle(Theme.text)
            Spacer()
            Menu {
                Button { navigation.section = .replies } label: {
                    Label("Gerenciar respostas e categorias", systemImage: "slider.horizontal.3")
                }
                Button { whatsapp.reload() } label: {
                    Label("Recarregar WhatsApp", systemImage: "arrow.clockwise")
                }
                Section("Zoom do WhatsApp: \(Int((whatsapp.zoom * 100).rounded()))%") {
                    Button { whatsapp.zoomOut() } label: { Label("Diminuir", systemImage: "minus.magnifyingglass") }
                    Button { whatsapp.zoomIn() } label: { Label("Aumentar", systemImage: "plus.magnifyingglass") }
                    Button { whatsapp.zoom = WhatsAppController.defaultZoom } label: {
                        Label("Padrão (\(Int(WhatsAppController.defaultZoom * 100))%)", systemImage: "arrow.uturn.backward")
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: sz(15), weight: .bold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: sz(30), height: sz(30))
                    .contentShape(Rectangle())
            }
            Button(action: onCollapse) {
                Image(systemName: "sidebar.trailing")
                    .font(.system(size: sz(15), weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: sz(30), height: sz(30))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Esconder painel")
        }
        .padding(.leading, sz(14))
        .padding(.trailing, sz(8))
        .frame(height: sz(50))
    }

    // MARK: Conversa aberta (Kanban + anotação)

    private func chatCard(_ chat: ActiveChat) -> some View {
        let hasNote = store.note(forKeys: chat.keys) != nil
        return VStack(alignment: .leading, spacing: sz(8)) {
            HStack(spacing: sz(8)) {
                VStack(alignment: .leading, spacing: sz(1)) {
                    Text(chat.name.isEmpty ? "Conversa" : chat.name)
                        .font(.system(size: sz(14), weight: .bold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    HStack(spacing: sz(6)) {
                        if let phone = chat.phone {
                            Text("+" + ChatKey.digits(phone))
                                .font(.system(size: sz(11), weight: .medium, design: .monospaced))
                                .foregroundStyle(Theme.muted)
                        }
                        if let segment = store.segment(forKeys: chat.keys) {
                            Text(segment)
                                .font(.system(size: sz(10.5), weight: .bold))
                                .foregroundStyle(Theme.red)
                                .padding(.horizontal, sz(6))
                                .padding(.vertical, sz(1))
                                .background(Theme.red.opacity(0.15))
                                .clipShape(Capsule())
                        }
                    }
                }
                Spacer(minLength: 4)
                Button {
                    showSaveContact = true
                } label: {
                    Image(systemName: "person.crop.circle.badge.plus")
                        .font(.system(size: sz(14), weight: .semibold))
                        .foregroundStyle(store.segment(forKeys: chat.keys) != nil ? Theme.red : Theme.muted)
                        .frame(width: sz(32), height: sz(32))
                        .background(Theme.panelRaised)
                        .clipShape(RoundedRectangle(cornerRadius: sz(8)))
                }
                .buttonStyle(.plain)
                .help("Salvar contato como Nome Segmento")
                .popover(isPresented: $showSaveContact, arrowEdge: .leading) {
                    SaveContactView(chat: chat) { showSaveContact = false }
                        .frame(width: sz(360))
                }
                Button {
                    showNote = true
                } label: {
                    Image(systemName: hasNote ? "note.text" : "square.and.pencil")
                        .font(.system(size: sz(14), weight: .semibold))
                        .foregroundStyle(hasNote ? Theme.red : Theme.muted)
                        .frame(width: sz(32), height: sz(32))
                        .background(Theme.panelRaised)
                        .clipShape(RoundedRectangle(cornerRadius: sz(8)))
                }
                .buttonStyle(.plain)
                .help("Anotação")
                .popover(isPresented: $showNote, arrowEdge: .leading) {
                    NoteEditor(chat: chat).frame(width: sz(360), height: sz(280))
                }
            }
        }
        .padding(sz(10))
        .background(Theme.panelRaised.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: sz(12)))
        .padding(.horizontal, sz(10))
        .padding(.bottom, sz(8))
    }

    // MARK: Busca e filtros

    private var searchRow: some View {
        HStack(spacing: sz(8)) {
            HStack(spacing: sz(6)) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                TextField("Pesquisar resposta rápida", text: $search)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .font(.system(size: sz(14)))
                if !search.isEmpty {
                    Button { search = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.muted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, sz(10))
            .frame(height: sz(36))
            .background(Theme.panelRaised)
            .clipShape(RoundedRectangle(cornerRadius: sz(9)))

            Button {
                editing = QuickReply(title: "", categoryId: currentCategoryId, steps: [ReplyStep(kind: .text)])
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: sz(15), weight: .bold))
                    .foregroundStyle(Theme.red)
                    .frame(width: sz(36), height: sz(36))
                    .overlay(RoundedRectangle(cornerRadius: sz(9)).stroke(Theme.red.opacity(0.6)))
            }
            .buttonStyle(.plain)
            .help("Nova resposta rápida")
        }
        .padding(.horizontal, sz(10))
    }

    private var currentCategoryId: String? {
        if case .category(let id) = filter { return id }
        return nil
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: sz(5)) {
                chip("Todas", selected: filter == .all) { filter = .all }
                chip("Mais usadas", selected: filter == .mostUsed) { filter = .mostUsed }
                categoryMenu
                typeMenu
                chip("Sem categoria", selected: filter == .uncategorized) { filter = .uncategorized }
            }
            .padding(.horizontal, sz(10))
            .padding(.vertical, sz(8))
        }
    }

    private var categoryMenu: some View {
        let selected: ReplyCategory? = {
            if case .category(let id) = filter { return store.category(id: id) }
            return nil
        }()
        return Menu {
            ForEach(store.data.categories) { category in
                Button {
                    filter = .category(category.id)
                } label: {
                    if selected?.id == category.id {
                        Label(category.name, systemImage: "checkmark")
                    } else {
                        Text(category.name)
                    }
                }
            }
            if store.data.categories.isEmpty { Text("Nenhuma categoria criada") }
        } label: {
            chipLabel(selected?.name ?? "Categoria", selected: selected != nil,
                      dot: selected?.colorHex, chevron: true)
        }
    }

    private var typeMenu: some View {
        let selected: StepKind? = {
            if case .type(let kind) = filter { return kind }
            return nil
        }()
        let kinds: [StepKind] = [.text, .audio, .image, .video, .document, .contact, .pix, .quoteImage, .quoteProposal]
        return Menu {
            ForEach(kinds, id: \.self) { kind in
                Button {
                    filter = .type(kind)
                } label: {
                    Label(kind.title, systemImage: selected == kind ? "checkmark" : kind.symbol)
                }
            }
        } label: {
            chipLabel(selected?.title ?? "Tipo", selected: selected != nil,
                      symbol: selected?.symbol, chevron: true)
        }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            chipLabel(title, selected: selected)
        }
        .buttonStyle(.plain)
    }

    private func chipLabel(_ title: String, selected: Bool, dot: String? = nil,
                           symbol: String? = nil, chevron: Bool = false) -> some View {
        HStack(spacing: sz(4)) {
            if let dot { ColorDot(hex: dot, size: 7) }
            if let symbol { Image(systemName: symbol).font(.system(size: sz(11))) }
            Text(title).lineLimit(1)
            if chevron { Image(systemName: "chevron.down").font(.system(size: sz(9), weight: .bold)).opacity(0.8) }
        }
        .font(.system(size: sz(12), weight: selected ? .bold : .semibold))
        .foregroundStyle(selected ? .white : Theme.text)
        .padding(.horizontal, sz(10))
        .frame(height: sz(26))
        .background(selected ? AnyShapeStyle(Theme.redGradient) : AnyShapeStyle(Theme.panelRaised))
        .clipShape(RoundedRectangle(cornerRadius: sz(7)))
    }

    // MARK: Lista

    private var filtered: [QuickReply] {
        var list = store.data.replies.filter { reply in
            switch filter {
            case .all, .mostUsed: return true
            case .uncategorized: return reply.categoryId == nil || store.category(id: reply.categoryId) == nil
            case .category(let id): return reply.categoryId == id
            case .type(let kind): return reply.steps.contains { $0.kind == kind }
            }
        }
        if !search.isEmpty {
            list = list.filter { reply in
                reply.title.localizedCaseInsensitiveContains(search) ||
                reply.steps.contains { $0.text?.localizedCaseInsensitiveContains(search) ?? false }
            }
        }
        if filter == .mostUsed {
            list = list.filter { (usage[$0.id] ?? 0) > 0 }
                .sorted { (usage[$0.id] ?? 0) > (usage[$1.id] ?? 0) }
        }
        return list
    }

    /// Arrastar só na lista completa e sem busca (como no WaSpeed: com filtro, a ordem não faz sentido).
    private var canReorder: Bool { filter == .all && search.isEmpty }

    private struct Folder: Identifiable {
        let id: String
        let name: String
        let colorHex: String?
        let categoryId: String?
        let replies: [QuickReply]
    }

    /// Pastas = categorias, na ordem delas; "Sem categoria" por último.
    private var folders: [Folder] {
        let replies = store.data.replies
        var result = store.data.categories.map { category in
            Folder(id: category.id, name: category.name, colorHex: category.colorHex, categoryId: category.id,
                   replies: replies.filter { $0.categoryId == category.id })
        }
        let known = Set(store.data.categories.map(\.id))
        let loose = replies.filter { $0.categoryId.map { !known.contains($0) } ?? true }
        if !loose.isEmpty {
            result.append(Folder(id: "_sem", name: "Sem categoria", colorHex: nil, categoryId: nil, replies: loose))
        }
        return result
    }

    private var closed: Set<String> {
        Set(closedFolders.split(separator: ",").map(String.init))
    }

    private func toggleFolder(_ id: String) {
        var set = closed
        if set.contains(id) { set.remove(id) } else { set.insert(id) }
        closedFolders = set.sorted().joined(separator: ",")
    }

    private var replyList: some View {
        let items = filtered
        let grouped = canReorder && !store.data.categories.isEmpty
        return ScrollView {
            LazyVStack(spacing: sz(4)) {
                if grouped {
                    let closedSet = closed
                    ForEach(folders) { folder in
                        folderHeader(folder, isClosed: closedSet.contains(folder.id))
                        if !closedSet.contains(folder.id) {
                            ForEach(folder.replies) { reply in row(reply) }
                        }
                    }
                } else {
                    ForEach(items) { reply in row(reply) }
                }
                if items.isEmpty {
                    VStack(spacing: sz(8)) {
                        Image(systemName: "bolt.slash").font(.system(size: sz(26))).foregroundStyle(Theme.red)
                        Text(filter == .mostUsed ? "Nenhuma resposta usada ainda" : "Nenhuma resposta rápida encontrada")
                            .font(.system(size: sz(13), weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, sz(40))
                } else if !canReorder {
                    Text("Para arrastar e mudar a ordem, volte para Todas e limpe a busca.")
                        .font(.system(size: sz(11)))
                        .foregroundStyle(Theme.muted.opacity(0.8))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, sz(10))
                }
            }
            .padding(sz(8))
        }
        // Soltou fora de uma resposta: termina o arraste.
        .onDrop(of: [ReplyDrag.type], isTargeted: nil) { _ in
            dragging = nil
            return true
        }
    }

    private func folderHeader(_ folder: Folder, isClosed: Bool) -> some View {
        Button {
            withAnimation(.easeOut(duration: 0.15)) { toggleFolder(folder.id) }
        } label: {
            HStack(spacing: sz(7)) {
                Image(systemName: "chevron.right")
                    .font(.system(size: sz(10), weight: .bold))
                    .foregroundStyle(Theme.muted)
                    .rotationEffect(.degrees(isClosed ? 0 : 90))
                Image(systemName: isClosed ? "folder.fill" : "folder")
                    .font(.system(size: sz(13), weight: .semibold))
                    .foregroundStyle(Color(hex: folder.colorHex ?? "#8a8f98"))
                Text(folder.name)
                    .font(.system(size: sz(12.5), weight: .bold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                Text("\(folder.replies.count)")
                    .font(.system(size: sz(11), weight: .semibold))
                    .foregroundStyle(Theme.muted)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, sz(8))
            .frame(height: sz(30))
            .background(RoundedRectangle(cornerRadius: sz(8)).fill(Theme.panelRaised.opacity(isClosed ? 0.35 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, sz(4))
        // Arrastou para o título da pasta: a resposta entra nela.
        .onDrop(of: [ReplyDrag.type], delegate: ReorderDrop(
            onEnter: {
                guard let dragging else { return }
                withAnimation(.easeOut(duration: 0.15)) { store.moveReply(id: dragging, toCategory: folder.categoryId) }
            },
            onDrop: { dragging = nil }))
    }

    @ViewBuilder
    private func row(_ reply: QuickReply) -> some View {
        let base = PanelReplyRow(reply: reply, enabled: whatsapp.activeChat != nil,
                                 lifted: dragging == reply.id,
                                 onSend: { send(reply) },
                                 onPreview: { preview(reply) })
            .contextMenu {
                Button { send(reply) } label: { Label("Enviar", systemImage: "paperplane.fill") }
                Button { preview(reply) } label: { Label("Editar e enviar", systemImage: "eye") }
                Button { editing = reply } label: { Label("Editar", systemImage: "pencil") }
                Button {
                    var copy = reply
                    copy.id = UUID().uuidString
                    copy.title = reply.title + " (cópia)"
                    store.upsert(copy)
                } label: { Label("Duplicar", systemImage: "plus.square.on.square") }
                Button(role: .destructive) { deleting = reply } label: { Label("Apagar", systemImage: "trash") }
            }
        if canReorder {
            base
                .onDrag {
                    dragging = reply.id
                    return ReplyDrag.provider(reply.id)
                }
                .onDrop(of: [ReplyDrag.type], delegate: ReorderDrop(
                    onEnter: {
                        guard let dragging, dragging != reply.id else { return }
                        withAnimation(.easeOut(duration: 0.15)) { store.moveReply(id: dragging, onto: reply.id) }
                    },
                    onDrop: { dragging = nil }))
        } else {
            base
        }
    }

    private func preview(_ reply: QuickReply) {
        guard let chat = whatsapp.activeChat else {
            toasts.show("Abra uma conversa no WhatsApp primeiro", error: true)
            return
        }
        previewing = PreviewTarget(reply: reply, chat: chat)
    }

    private func send(_ reply: QuickReply) {
        guard let chat = whatsapp.activeChat else {
            toasts.show("Abra uma conversa no WhatsApp primeiro", error: true)
            return
        }
        runner.run(reply, on: chat)
        usage = ReplyUsage.increment(reply.id)
    }

    // MARK: Colar orçamento

    private var quoteFooter: some View {
        let chat = whatsapp.activeChat
        return VStack(spacing: sz(6)) {
            Rectangle().fill(Theme.line).frame(height: sz(1))
            HStack(spacing: sz(6)) {
                Button {
                    guard let chat else { return toasts.show("Abra uma conversa no WhatsApp primeiro", error: true) }
                    runner.run(step: ReplyStep(kind: .quoteImage), title: "Orçamento", on: chat)
                } label: {
                    Label("Colar orçamento", systemImage: "doc.on.clipboard.fill")
                        .font(.system(size: sz(13), weight: .bold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(RedButtonStyle(compact: true))
                .opacity(chat == nil ? 0.5 : 1)

                Button {
                    guard let chat else { return toasts.show("Abra uma conversa no WhatsApp primeiro", error: true) }
                    guard quote.lastProposal != nil else {
                        toasts.show("Gere a proposta em PDF na aba Orçamento", error: true)
                        return
                    }
                    runner.run(step: ReplyStep(kind: .quoteProposal), title: "Proposta em PDF", on: chat)
                } label: {
                    Label("PDF", systemImage: "doc.text.fill")
                        .font(.system(size: sz(13), weight: .semibold))
                }
                .buttonStyle(DarkButtonStyle(compact: true))
                .opacity(chat == nil || quote.lastProposal == nil ? 0.5 : 1)
                .help(quote.lastProposal.map { "Enviar \($0.fileName)" } ?? "Gere a proposta na aba Orçamento")
            }
            .padding(.horizontal, sz(10))
            .padding(.bottom, sz(10))
        }
    }
}

/// Item da lista do painel: um toque envia na conversa aberta; o olho abre "Editar e enviar".
private struct PanelReplyRow: View {
    @EnvironmentObject private var store: DataStore
    let reply: QuickReply
    let enabled: Bool
    /// Está sendo arrastada.
    let lifted: Bool
    let onSend: () -> Void
    let onPreview: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: sz(2)) {
            Button(action: onSend) {
                HStack(spacing: sz(10)) {
                    Image(systemName: mainKind.symbol)
                        .font(.system(size: sz(15), weight: .semibold))
                        .foregroundStyle(Color(hex: store.category(id: reply.categoryId)?.colorHex ?? "#ff3345"))
                        .frame(width: sz(32), height: sz(32))
                        .background(Theme.panelRaised)
                        .clipShape(RoundedRectangle(cornerRadius: sz(8)))
                    VStack(alignment: .leading, spacing: sz(2)) {
                        Text(reply.title.isEmpty ? "Sem título" : reply.title)
                            .font(.system(size: sz(14), weight: .semibold))
                            .foregroundStyle(Theme.text)
                            .lineLimit(1)
                        Text(preview)
                            .font(.system(size: sz(11.5)))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if hovering && enabled {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: sz(13)))
                            .foregroundStyle(Theme.red)
                    }
                }
                .padding(.leading, sz(8))
                .padding(.vertical, sz(6))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: onPreview) {
                Image(systemName: "eye")
                    .font(.system(size: sz(13), weight: .semibold))
                    .foregroundStyle(hovering ? Theme.text : Theme.muted.opacity(0.75))
                    .frame(width: sz(34), height: sz(40))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Ver e editar só para este envio")
        }
        .background(
            RoundedRectangle(cornerRadius: sz(10))
                .fill(lifted ? Theme.red.opacity(0.18) : hovering ? Theme.panelRaised : Color.clear)
        )
        .contentShape(RoundedRectangle(cornerRadius: sz(10)))
        .onHover { hovering = $0 }
    }

    private var mainKind: StepKind {
        reply.steps.first(where: { $0.kind.sendsMessage })?.kind ?? reply.steps.first?.kind ?? .text
    }

    private var preview: String {
        if let text = reply.steps.first(where: { $0.kind == .text })?.text, !text.isEmpty {
            return text.replacingOccurrences(of: "\n", with: " ")
        }
        return reply.steps.map(\.kind.title).joined(separator: " → ")
    }
}

/// Arrastar resposta: tipo próprio do app (não vira texto se cair no WhatsApp).
enum ReplyDrag {
    static let type = UTType(exportedAs: "com.bsllight.bslcrm.reply")

    static func provider(_ id: String) -> NSItemProvider {
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier: type.identifier, visibility: .ownProcess) { done in
            done(Data(id.utf8), nil)
            return nil
        }
        return provider
    }
}

/// Reordena ao passar por cima (a lista anda junto com o dedo/mouse) e termina ao soltar.
private struct ReorderDrop: DropDelegate {
    let onEnter: () -> Void
    let onDrop: () -> Void

    func dropEntered(info: DropInfo) { onEnter() }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
    func performDrop(info: DropInfo) -> Bool {
        onDrop()
        return true
    }
}

/// Contagem de uso das respostas (para o filtro "Mais usadas"), só neste iPad.
enum ReplyUsage {
    private static let key = "bsl.replyUsage"

    static func load() -> [String: Int] {
        UserDefaults.standard.dictionary(forKey: key) as? [String: Int] ?? [:]
    }

    static func increment(_ id: String) -> [String: Int] {
        var all = load()
        all[id, default: 0] += 1
        UserDefaults.standard.set(all, forKey: key)
        return all
    }
}

/// Colunas do Kanban em que a conversa está + menu para mover.
struct ColumnChips: View {
    @EnvironmentObject private var store: DataStore
    let chat: ActiveChat

    var body: some View {
        let current = store.columns(for: chat)
        Menu {
            Section("Mover para") {
                ForEach(store.data.columns) { column in
                    Button {
                        store.add(chat: chat, toColumn: column.id, exclusive: true)
                    } label: {
                        if current.contains(where: { $0.id == column.id }) {
                            Label(column.name, systemImage: "checkmark")
                        } else {
                            Text(column.name)
                        }
                    }
                }
            }
            if !current.isEmpty {
                Section("Também em") {
                    ForEach(store.data.columns.filter { c in !current.contains(where: { $0.id == c.id }) }) { column in
                        Button("+ \(column.name)") { store.add(chat: chat, toColumn: column.id) }
                    }
                }
                Button(role: .destructive) {
                    store.remove(chat: chat, fromColumn: nil)
                } label: {
                    Label("Tirar do Kanban", systemImage: "trash")
                }
            }
        } label: {
            HStack(spacing: sz(6)) {
                Image(systemName: "rectangle.split.3x1")
                    .foregroundStyle(Theme.muted)
                if current.isEmpty {
                    Text("Adicionar ao Kanban").foregroundStyle(Theme.muted)
                } else {
                    ForEach(current.prefix(2)) { column in
                        HStack(spacing: sz(5)) {
                            ColorDot(hex: column.colorHex, size: 8)
                            Text(column.name).lineLimit(1)
                        }
                    }
                    if current.count > 2 { Text("+\(current.count - 2)") }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.system(size: sz(10), weight: .bold))
            }
            .font(.system(size: sz(12.5), weight: .semibold))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, sz(10))
            .frame(height: sz(30))
            .frame(maxWidth: .infinity)
            .background(Theme.panelRaised)
            .clipShape(RoundedRectangle(cornerRadius: sz(8)))
        }
    }
}

struct NoteEditor: View {
    @EnvironmentObject private var store: DataStore
    let chat: ActiveChat
    @State private var text = ""
    @State private var saveTask: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: sz(10)) {
            Text("Anotação · \(chat.name)").font(.headline).foregroundStyle(Theme.text)
            TextEditor(text: $text)
                .scrollContentBackground(.hidden)
                .padding(sz(8))
                .background(Theme.panelRaised)
                .clipShape(RoundedRectangle(cornerRadius: sz(10)))
            Text("Salvo automaticamente, só neste iPad.").font(.caption).foregroundStyle(Theme.muted)
        }
        .padding(sz(16))
        .background(Theme.panel)
        .onAppear { text = store.note(forKeys: chat.keys)?.text ?? "" }
        // Salva 0,8 s depois de parar de digitar (e ao fechar), não a cada letra.
        .onChange(of: text) { value in
            saveTask?.cancel()
            saveTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 800_000_000)
                guard !Task.isCancelled else { return }
                store.setNote(value, for: chat)
            }
        }
        .onDisappear {
            saveTask?.cancel()
            if text != (store.note(forKeys: chat.keys)?.text ?? "") { store.setNote(text, for: chat) }
        }
    }
}
