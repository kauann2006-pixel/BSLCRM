import SwiftUI
import AVKit
import UniformTypeIdentifiers

/// Aba Vídeos: vídeos de painel importados de um .zip.
/// 1 toque abre a miniatura; 2 toques enviam direto para a conversa aberta no WhatsApp.
struct VideosScreen: View {
    @EnvironmentObject private var library: VideoLibrary
    @EnvironmentObject private var whatsapp: WhatsAppController
    @EnvironmentObject private var runner: ReplyRunner
    @EnvironmentObject private var toasts: ToastCenter
    @State private var search = ""
    @State private var picking = false
    @State private var previewing: VideoLibrary.Item?
    @State private var deletingFolder: String?

    private let columns = [GridItem(.adaptive(minimum: 220, maximum: 320), spacing: 14)]

    var body: some View {
        VStack(spacing: 0) {
            header
            if library.items.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 22, pinnedViews: []) {
                        ForEach(sections) { group in
                            section(group.id, group.items)
                        }
                        if sections.isEmpty {
                            Text("Nada encontrado para \"\(search)\".")
                                .foregroundStyle(Theme.muted)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 60)
                        }
                    }
                    .padding(20)
                }
            }
        }
        .background(Theme.background)
        .overlay(alignment: .top) {
            if let progress = runner.progress {
                RunProgressBanner(progress: progress)
                    .padding(.top, 76)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: runner.progress)
        .fileImporter(isPresented: $picking, allowedContentTypes: [.zip]) { result in
            guard case .success(let url) = result else { return }
            library.importZip(url) { outcome in
                switch outcome {
                case .success(let count): toasts.show("\(count) vídeos e imagens importados.")
                case .failure(let error): toasts.show(error.localizedDescription, error: true)
                }
            }
        }
        .sheet(item: $previewing) { item in
            VideoPreview(item: item) {
                previewing = nil
                send(item)
            }
        }
        .confirmationDialog("Apagar a pasta \"\(deletingFolder ?? "")\" e todos os vídeos dela?",
                            isPresented: Binding(get: { deletingFolder != nil }, set: { if !$0 { deletingFolder = nil } }),
                            titleVisibility: .visible) {
            Button("Apagar pasta", role: .destructive) {
                if let folder = deletingFolder { library.deleteFolder(folder) }
                deletingFolder = nil
            }
        }
        .onAppear { library.refresh() }
    }

    // MARK: Cabeçalho

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Vídeos de painel")
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundStyle(Theme.text)
                targetLine
            }
            Spacer()
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                TextField("Buscar vídeo", text: $search)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
            }
            .padding(.horizontal, 10)
            .frame(width: 240, height: 38)
            .background(Theme.panelRaised)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            if library.importing {
                HStack(spacing: 8) {
                    ProgressView().tint(Theme.red)
                    Text(library.importStatus).font(.system(size: 13)).foregroundStyle(Theme.muted)
                }
            } else {
                Button { picking = true } label: {
                    Label("Importar .zip", systemImage: "square.and.arrow.down.fill")
                }
                .buttonStyle(RedButtonStyle(compact: true))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Theme.panel)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
    }

    private var targetLine: some View {
        HStack(spacing: 6) {
            if let chat = whatsapp.activeChat {
                Image(systemName: "paperplane.fill").foregroundStyle(Theme.red)
                Text("Enviar para **\(chat.name.isEmpty ? "conversa aberta" : chat.name)** · 1 toque: ver · 2 toques: enviar")
            } else {
                Image(systemName: "exclamationmark.circle").foregroundStyle(Theme.red)
                Text("Abra uma conversa no WhatsApp para enviar")
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(Theme.muted)
        .lineLimit(1)
    }

    // MARK: Lista

    private struct FolderGroup: Identifiable {
        let id: String
        let items: [VideoLibrary.Item]
    }

    private var sections: [FolderGroup] {
        let filtered = search.isEmpty ? library.items : library.items.filter {
            $0.name.localizedCaseInsensitiveContains(search) || $0.folder.localizedCaseInsensitiveContains(search)
        }
        var order: [String] = []
        var grouped: [String: [VideoLibrary.Item]] = [:]
        for item in filtered {
            if grouped[item.folder] == nil { order.append(item.folder) }
            grouped[item.folder, default: []].append(item)
        }
        return order.map { FolderGroup(id: $0, items: grouped[$0] ?? []) }
    }

    private func section(_ folder: String, _ items: [VideoLibrary.Item]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "folder.fill").foregroundStyle(Theme.red)
                Text(folder).font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.text)
                Text("\(items.count)").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.muted)
                Spacer()
                Menu {
                    Button(role: .destructive) { deletingFolder = folder } label: {
                        Label("Apagar pasta", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis").foregroundStyle(Theme.muted).frame(width: 30, height: 30)
                }
            }
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(items) { item in
                    VideoTile(item: item)
                        .onTapGesture(count: 2) { send(item) }
                        .onTapGesture(count: 1) { previewing = item }
                        .contextMenu {
                            Button { send(item) } label: { Label("Enviar para a conversa", systemImage: "paperplane.fill") }
                            Button { previewing = item } label: { Label("Ver", systemImage: "play.fill") }
                            Button(role: .destructive) { library.delete(item) } label: { Label("Apagar", systemImage: "trash") }
                        }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "play.rectangle.on.rectangle.fill")
                .font(.system(size: 44))
                .foregroundStyle(Theme.red)
            Text("Nenhum vídeo ainda")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.text)
            Text("Toque em **Importar .zip** e escolha o seu zip de mídias. Cada zip vira uma pasta aqui.\nTambém dá para colocar vídeos direto pelo app Arquivos, na pasta BSL CRM › Vídeos de painel.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: 520)
            Button { picking = true } label: {
                Label("Importar .zip", systemImage: "square.and.arrow.down.fill")
            }
            .buttonStyle(RedButtonStyle())
            .disabled(library.importing)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func send(_ item: VideoLibrary.Item) {
        guard let chat = whatsapp.activeChat else {
            toasts.show("Abra uma conversa no WhatsApp primeiro", error: true)
            return
        }
        runner.sendLocalFile(item.url, mime: item.mime, isVideo: item.isVideo, title: item.name, on: chat)
    }
}

/// Miniatura do vídeo com nome, tamanho e ícone de play.
private struct VideoTile: View {
    @EnvironmentObject private var library: VideoLibrary
    let item: VideoLibrary.Item
    @State private var thumbnail: UIImage?
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                Rectangle().fill(Theme.panelRaised)
                if let thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                } else {
                    ProgressView().tint(Theme.muted)
                }
                if item.isVideo {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(.white.opacity(0.9))
                        .shadow(color: .black.opacity(0.5), radius: 6)
                }
            }
            .aspectRatio(16 / 9, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(hovering ? Theme.red : Theme.line, lineWidth: hovering ? 2 : 1))
            HStack {
                Text(item.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(ByteCountFormatter.string(fromByteCount: Int64(item.size), countStyle: .file))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.muted)
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .task(id: item.id) {
            thumbnail = library.cachedThumbnail(for: item)
            if thumbnail == nil { thumbnail = await library.thumbnail(for: item) }
        }
    }
}

/// Miniatura aberta (1 toque): toca o vídeo e tem o botão de enviar.
private struct VideoPreview: View {
    @EnvironmentObject private var whatsapp: WhatsAppController
    @Environment(\.dismiss) private var dismiss
    let item: VideoLibrary.Item
    let onSend: () -> Void
    @State private var player: AVPlayer?

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text(item.name)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                Spacer()
                Button("Fechar") { dismiss() }
                    .buttonStyle(DarkButtonStyle(compact: true))
            }
            Group {
                if item.isVideo, let player {
                    VideoPlayer(player: player)
                } else if let image = UIImage(contentsOfFile: item.url.path) {
                    Image(uiImage: image).resizable().scaledToFit()
                } else {
                    Color.black
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .onTapGesture(count: 2) { onSend() }

            Button(action: onSend) {
                Label(whatsapp.activeChat.map { "Enviar para \($0.name.isEmpty ? "a conversa" : $0.name)" } ?? "Enviar",
                      systemImage: "paperplane.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(RedButtonStyle())
        }
        .padding(20)
        .frame(minWidth: 640, minHeight: 520)
        .background(Theme.panel)
        .onAppear {
            if item.isVideo {
                let player = AVPlayer(url: item.url)
                self.player = player
                player.play()
            }
        }
        .onDisappear { player?.pause() }
    }
}
