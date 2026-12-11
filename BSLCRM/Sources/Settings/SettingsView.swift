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
    @AppStorage(UIScale.key) private var uiScale = 1.0
    @AppStorage("bsl.pagesZoom") private var pagesZoom = 1.0
    @AppStorage(ContactAutoSaver.enabledKey) private var autoSaveContacts = true
    @AppStorage(ContactAutoSaver.suffixKey) private var autoSaveSuffix = ""
    @ObservedObject private var backup = AutoBackup.shared
    @State private var pickingBackupFolder = false
    @State private var openAIKeyInput = ""
    @State private var openAIKeySaved = OpenAIKey.isSet
    @AppStorage(AudioTranscripts.autoKey) private var autoTranscribe = true
    @State private var anthropicKeyInput = ""
    @State private var anthropicKeySaved = AnthropicKey.isSet

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: sz(18)) {
                Text("Ajustes").font(.system(size: sz(30), weight: .heavy)).foregroundStyle(Theme.text)

                card(title: "Tamanho", symbol: "textformat.size") {
                    Text("Tamanho do app: menus, painel de respostas, Kanban, botões e textos.")
                        .foregroundStyle(Theme.muted)
                    HStack(spacing: sz(6)) {
                        stepButton("minus") { stepScale(-1) }
                        ForEach(UIScale.presets, id: \.self) { value in
                            presetButton(value, selected: abs(uiScale - value) < 0.001) { uiScale = value }
                        }
                        stepButton("plus") { stepScale(1) }
                    }

                    Divider().overlay(Theme.line)
                    zoomRow("WhatsApp", value: $whatsapp.zoom, range: WhatsAppController.zoomRange,
                            standard: WhatsAppController.defaultZoom)
                    zoomRow("Orçamento, Cadastro e Pedidos", value: $pagesZoom, range: 0.5...1.5, standard: 1.0)
                }

                card(title: "Backup automático", symbol: "clock.arrow.circlepath") {
                    Text("Uma vez por dia o app grava Kanban, respostas rápidas (com áudios, vídeos e imagens), anotações e segmentos num arquivo **.bslbackup** na pasta que você escolher. Escolha uma pasta do **iCloud Drive** (ou Google Drive): se o app for apagado, o backup continua lá. Ficam os \(AutoBackup.keep) mais recentes.")
                        .foregroundStyle(Theme.muted)
                    if let folder = backup.folderName {
                        Label("Pasta: \(folder)", systemImage: "folder.fill").foregroundStyle(Theme.text)
                        if let last = backup.lastBackup {
                            Text("Último backup: \(last.formatted(date: .abbreviated, time: .shortened))")
                                .font(.system(size: sz(13))).foregroundStyle(Theme.muted)
                        } else {
                            Text("Ainda sem backup.").font(.system(size: sz(13))).foregroundStyle(Theme.muted)
                        }
                    }
                    if let error = backup.lastError {
                        Text(error).font(.system(size: sz(13))).foregroundStyle(Theme.red)
                    }
                    HStack {
                        Button { pickingBackupFolder = true } label: {
                            Label(backup.folderName == nil ? "Escolher pasta" : "Trocar pasta", systemImage: "folder.badge.plus")
                        }
                        .buttonStyle(backup.folderName == nil ? AnyButtonStyle(RedButtonStyle()) : AnyButtonStyle(DarkButtonStyle()))
                        if backup.folderName != nil {
                            Button { backup.run(store: store, force: true) } label: {
                                if backup.running {
                                    HStack { ProgressView().tint(Theme.text); Text("Fazendo backup…") }
                                } else {
                                    Label("Fazer backup agora", systemImage: "arrow.clockwise.icloud")
                                }
                            }
                            .buttonStyle(DarkButtonStyle())
                            .disabled(backup.running)
                        }
                    }
                    Text("Para restaurar: **Importar da WaSpeed → Escolher arquivo** e escolha o .bslbackup.")
                        .font(.caption).foregroundStyle(Theme.muted)
                }

                card(title: "Contatos", symbol: "person.crop.circle.badge.plus") {
                    Toggle(isOn: $autoSaveContacts) {
                        VStack(alignment: .leading, spacing: sz(2)) {
                            Text("Salvar contatos sozinho").foregroundStyle(Theme.text)
                            Text("Quem mandar mensagem e não estiver salvo é salvo no WhatsApp com o primeiro nome do perfil (e o segmento, se você já escolheu). Sem nome no perfil, espera a próxima mensagem. Funciona com o app aberto.")
                                .font(.system(size: sz(12))).foregroundStyle(Theme.muted)
                        }
                    }
                    .tint(Theme.red)
                    HStack {
                        Text("Sobrenome quando não há segmento").foregroundStyle(Theme.text)
                        Spacer()
                        TextField("ex.: BSL (vazio = só o nome)", text: $autoSaveSuffix)
                            .multilineTextAlignment(.trailing)
                            .frame(width: sz(240))
                    }
                }

                card(title: "Claude nos Pedidos", symbol: "sparkles") {
                    Text("Na aba Pedidos, o botão Claude abre uma conversa: você escreve ou dita o pedido e ele lança no site, parando para você confirmar antes de gravar/enviar. Usa a API da Anthropic, que é cobrada à parte da assinatura do Claude (crie a chave em console.anthropic.com → API Keys). A chave fica no Keychain do iPad e não aparece de novo.")
                        .foregroundStyle(Theme.muted)
                    if anthropicKeySaved {
                        HStack {
                            Label("Chave salva", systemImage: "checkmark.seal.fill").foregroundStyle(Theme.text)
                            Spacer()
                            Button(role: .destructive) {
                                AnthropicKey.delete()
                                anthropicKeySaved = false
                            } label: { Label("Apagar chave", systemImage: "trash") }
                            .buttonStyle(DarkButtonStyle())
                        }
                    } else {
                        HStack {
                            SecureField("Cole a chave da Anthropic (sk-ant-…)", text: $anthropicKeyInput)
                                .textInputAutocapitalization(.never)
                                .disableAutocorrection(true)
                                .padding(sz(10))
                                .background(Theme.panelRaised)
                                .clipShape(RoundedRectangle(cornerRadius: sz(10)))
                            Button {
                                if AnthropicKey.save(anthropicKeyInput) {
                                    anthropicKeySaved = true
                                    anthropicKeyInput = ""
                                    toasts.show("Chave da Anthropic salva.")
                                } else {
                                    toasts.show("Não consegui salvar a chave.", error: true)
                                }
                            } label: { Label("Salvar", systemImage: "key.fill") }
                            .buttonStyle(RedButtonStyle())
                            .disabled(anthropicKeyInput.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                }

                card(title: "Transcrição de áudio", symbol: "waveform") {
                    Text("Transcreve os áudios dos clientes com a OpenAI e mostra o texto embaixo do áudio, na própria conversa (e no painel → Áudios do cliente). O áudio vai para a OpenAI e o texto fica salvo só neste iPad. A chave fica guardada no Keychain do iPad e não aparece de novo.")
                        .foregroundStyle(Theme.muted)
                    Toggle(isOn: $autoTranscribe) {
                        VStack(alignment: .leading, spacing: sz(2)) {
                            Text("Transcrever sozinho").foregroundStyle(Theme.text)
                            Text("Os últimos 10 áudios recebidos da conversa aberta, sem precisar tocar em nada.")
                                .font(.system(size: sz(12))).foregroundStyle(Theme.muted)
                        }
                    }
                    .tint(Theme.red)
                    .onChange(of: autoTranscribe) { _ in AudioTranscripts.shared.settingsChanged() }
                    if openAIKeySaved {
                        HStack {
                            Label("Chave salva", systemImage: "checkmark.seal.fill").foregroundStyle(Theme.text)
                            Spacer()
                            Button(role: .destructive) {
                                OpenAIKey.delete()
                                openAIKeySaved = false
                                AudioTranscripts.shared.settingsChanged()
                            } label: { Label("Apagar chave", systemImage: "trash") }
                            .buttonStyle(DarkButtonStyle())
                        }
                    } else {
                        HStack {
                            SecureField("Cole a chave da OpenAI (sk-…)", text: $openAIKeyInput)
                                .textInputAutocapitalization(.never)
                                .disableAutocorrection(true)
                                .padding(sz(10))
                                .background(Theme.panelRaised)
                                .clipShape(RoundedRectangle(cornerRadius: sz(10)))
                            Button {
                                if OpenAIKey.save(openAIKeyInput) {
                                    openAIKeySaved = true
                                    openAIKeyInput = ""
                                    AudioTranscripts.shared.settingsChanged()
                                    toasts.show("Chave da OpenAI salva.")
                                } else {
                                    toasts.show("Não consegui salvar a chave.", error: true)
                                }
                            } label: { Label("Salvar", systemImage: "key.fill") }
                            .buttonStyle(RedButtonStyle())
                            .disabled(openAIKeyInput.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                }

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
            .padding(sz(24))
            .frame(maxWidth: sz(820), alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .sheet(isPresented: $showRestore) { RestoreBackupView() }
        .background {
            Color.clear.fileImporter(isPresented: $pickingBackupFolder, allowedContentTypes: [.folder]) { result in
                if case .success(let url) = result {
                    backup.setFolder(url)
                    backup.run(store: store, force: true)
                }
            }
        }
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

    private func stepScale(_ direction: Int) {
        let presets = UIScale.presets
        let index = presets.firstIndex(where: { abs($0 - uiScale) < 0.001 }) ?? presets.firstIndex(of: 1.0)!
        uiScale = presets[min(max(index + direction, 0), presets.count - 1)]
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: sz(20))
        }
        .buttonStyle(DarkButtonStyle(compact: true))
    }

    private func presetButton(_ value: Double, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text("\(Int((value * 100).rounded()))%")
                .font(.system(size: sz(14), weight: selected ? .heavy : .semibold, design: .rounded))
                .foregroundStyle(selected ? .white : Theme.text)
                .padding(.horizontal, sz(12))
                .padding(.vertical, sz(8))
                .background(selected ? AnyShapeStyle(Theme.redGradient) : AnyShapeStyle(Theme.panelRaised))
                .clipShape(RoundedRectangle(cornerRadius: sz(9)))
        }
        .buttonStyle(.plain)
    }

    private func zoomRow(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, standard: Double) -> some View {
        VStack(alignment: .leading, spacing: sz(6)) {
            Text("Zoom das páginas: \(title)")
                .font(.system(size: sz(14), weight: .semibold))
                .foregroundStyle(Theme.text)
            HStack(spacing: sz(12)) {
                Text("\(Int((value.wrappedValue * 100).rounded()))%")
                    .font(.system(size: sz(15), weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .frame(width: sz(56), alignment: .leading)
                Slider(value: value, in: range, step: 0.05).tint(Theme.red)
                Button("Padrão") { value.wrappedValue = standard }
                    .buttonStyle(DarkButtonStyle(compact: true))
            }
        }
    }

    private func card<Content: View>(title: String, symbol: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: sz(12)) {
            Label(title, systemImage: symbol)
                .font(.system(size: sz(18), weight: .bold))
                .foregroundStyle(Theme.text)
            content()
        }
        .padding(sz(20))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel)
        .overlay(RoundedRectangle(cornerRadius: sz(16)).stroke(Theme.line))
        .clipShape(RoundedRectangle(cornerRadius: sz(16)))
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

/// Permite escolher o estilo do botão com um operador ternário.
struct AnyButtonStyle: ButtonStyle {
    private let make: (Configuration) -> AnyView
    init<S: ButtonStyle>(_ style: S) { make = { AnyView(style.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}
