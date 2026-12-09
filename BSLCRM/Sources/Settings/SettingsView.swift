import SwiftUI
import UniformTypeIdentifiers

/// Aba Ajustes: importar da WaSpeed, backup, WhatsApp.
struct SettingsView: View {
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var whatsapp: WhatsAppController
    @EnvironmentObject private var quote: QuoteController
    @EnvironmentObject private var toasts: ToastCenter
    @State private var picking: PickTarget?
    private enum PickTarget { case waspeed, backup }
    @State private var importing = false
    @State private var importStatus = ""
    @State private var pendingImport: (AppData, WaSpeedImporter.Summary)?
    @State private var confirmLogout = false
    @State private var errorMessage: String?
    @State private var showRestore = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Ajustes").font(.system(size: 30, weight: .heavy)).foregroundStyle(Theme.text)

                card(title: "Backup da BSL na nuvem", symbol: "icloud.and.arrow.down.fill") {
                    Text("Seu backup da WaSpeed já vem guardado (criptografado). Toque em Restaurar e digite o código de 20 letras.")
                        .foregroundStyle(Theme.muted)
                    Button { showRestore = true } label: { Label("Restaurar backup da BSL", systemImage: "icloud.and.arrow.down") }
                        .buttonStyle(RedButtonStyle())
                }

                card(title: "Importar da WaSpeed", symbol: "square.and.arrow.down.fill") {
                    Text("Traz o Kanban (colunas e conversas), as respostas rápidas com áudios, vídeos e imagens, as categorias e as anotações. Escolha o arquivo **BSL-backup.bslbackup** (ou o **WaSpeed-backup.zip**, ou o **000005.log** da pasta \"Local Extension Settings\"). Tokens e chaves de API do backup são ignorados.")
                        .foregroundStyle(Theme.muted)
                    if importing {
                        HStack { ProgressView().tint(Theme.red); Text(importStatus).foregroundStyle(Theme.text) }
                    } else {
                        Button { picking = .waspeed } label: { Label("Escolher arquivo da WaSpeed", systemImage: "folder") }
                            .buttonStyle(RedButtonStyle())
                    }
                }

                card(title: "Backup do BSL CRM", symbol: "externaldrive.fill") {
                    Text("Exporta Kanban, respostas e anotações (sem os arquivos de mídia) para guardar ou levar para outro iPad.")
                        .foregroundStyle(Theme.muted)
                    HStack {
                        Button { exportBackup() } label: { Label("Exportar", systemImage: "square.and.arrow.up") }
                            .buttonStyle(DarkButtonStyle())
                        Button { picking = .backup } label: { Label("Restaurar", systemImage: "arrow.counterclockwise") }
                            .buttonStyle(DarkButtonStyle())
                    }
                }

                card(title: "WhatsApp", symbol: "message.fill") {
                    Text(whatsapp.isAuthenticated ? "Conectado." : "Não conectado. Abra a aba WhatsApp e leia o QR code com o celular.")
                        .foregroundStyle(Theme.muted)
                    HStack(spacing: 12) {
                        Text("Zoom: \(Int((whatsapp.zoom * 100).rounded()))%")
                            .font(.system(size: 15, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.text)
                            .frame(width: 110, alignment: .leading)
                        Slider(value: $whatsapp.zoom, in: WhatsAppController.zoomRange, step: 0.05)
                            .tint(Theme.red)
                        Button("Padrão") { whatsapp.zoom = WhatsAppController.defaultZoom }
                            .buttonStyle(DarkButtonStyle(compact: true))
                    }
                    HStack {
                        Button { whatsapp.reload() } label: { Label("Recarregar", systemImage: "arrow.clockwise") }
                            .buttonStyle(DarkButtonStyle())
                        Button(role: .destructive) { confirmLogout = true } label: {
                            Label("Desconectar deste iPad", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                        .buttonStyle(DarkButtonStyle())
                    }
                    Text("Aviso: ferramentas que modificam o WhatsApp Web não são oficiais. Evite envios em massa para não ter o número restringido.")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }

                card(title: "Orçamento", symbol: "doc.richtext.fill") {
                    Text("Fazedor de Orçamento BSL integrado. Recarregue se algo travar.").foregroundStyle(Theme.muted)
                    Button { quote.reload() } label: { Label("Recarregar orçamento", systemImage: "arrow.clockwise") }
                        .buttonStyle(DarkButtonStyle())
                }

                Text("BSL CRM \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }
            .padding(24)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .sheet(isPresented: $showRestore) { RestoreBackupView() }
        .fileImporter(isPresented: Binding(get: { picking != nil }, set: { if !$0 { picking = nil } }),
                      allowedContentTypes: picking == .backup ? [.json] : [.zip, .data, .item]) { result in
            let target = picking
            picking = nil
            guard case .success(let url) = result else { return }
            if target == .backup { restoreBackup(url) } else { runImport(url) }
        }
        .confirmationDialog("Importar da WaSpeed", isPresented: Binding(get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } }),
                            titleVisibility: .visible) {
            Button("Substituir meus dados atuais", role: .destructive) {
                if let pending = pendingImport { store.replaceAll(with: pending.0); toasts.show("Dados da WaSpeed importados!") }
                pendingImport = nil
            }
            Button("Cancelar", role: .cancel) { pendingImport = nil }
        } message: {
            if let summary = pendingImport?.1 {
                Text("Encontrei \(summary.columns) colunas com \(summary.cards) conversas, \(summary.replies) respostas rápidas (\(summary.mediaFiles) mídias), \(summary.categories) categorias e \(summary.notes) anotações. Isso substitui o Kanban e as respostas atuais.")
            }
        }
        .confirmationDialog("Desconectar o WhatsApp deste iPad?", isPresented: $confirmLogout, titleVisibility: .visible) {
            Button("Desconectar", role: .destructive) { Task { await whatsapp.logout() } }
        }
        .alert("Erro", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(errorMessage ?? "") }
    }

    private func card<Content: View>(title: String, symbol: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Theme.text)
            content()
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func runImport(_ url: URL) {
        importing = true
        importStatus = "Preparando…"
        let mediaDirectory = store.mediaURL
        Task.detached(priority: .userInitiated) {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                let result: (AppData, WaSpeedImporter.Summary)
                if BSLBackup.isPack(url) {
                    // Arquivo "BSL-backup.bslbackup" já convertido (Kanban, respostas e mídias).
                    Task { @MainActor in importStatus = "Copiando áudios, vídeos e imagens…" }
                    result = try BSLBackup.importPack(url, mediaDirectory: mediaDirectory)
                } else {
                    result = try WaSpeedImporter.importBackup(at: url, mediaDirectory: mediaDirectory) { message in
                        Task { @MainActor in importStatus = message }
                    }
                }
                await MainActor.run {
                    importing = false
                    pendingImport = result
                }
            } catch {
                await MainActor.run {
                    importing = false
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func exportBackup() {
        guard let data = try? JSONEncoder.bsl.encode(store.data) else { return }
        let name = "bsl-crm-backup-\(Date().formatted(.iso8601.year().month().day())).json"
        Task { _ = await quote.share(data: data, fileName: name) }
    }

    private func restoreBackup(_ url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder.bsl.decode(AppData.self, from: data)
            store.data = decoded
            toasts.show("Backup restaurado.")
        } catch {
            errorMessage = "Esse arquivo não é um backup válido do BSL CRM."
        }
    }
}
