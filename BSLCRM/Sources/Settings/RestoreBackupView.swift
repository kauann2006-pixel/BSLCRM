import SwiftUI

/// Restaura o backup da BSL guardado na nuvem (criptografado) com o código de 20 letras.
struct RestoreBackupView: View {
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.dismiss) private var dismiss
    @AppStorage("bsl.restoredBackupId") private var restoredId = ""
    @AppStorage("bsl.dismissedBackupId") private var dismissedId = ""

    @State private var manifest: BSLBackup.Manifest?
    @State private var loadingManifest = true
    @State private var code = ""
    @State private var running = false
    @State private var status = ""
    @State private var fraction = 0.0
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: sz(16)) {
            HStack(spacing: sz(10)) {
                Image(systemName: "icloud.and.arrow.down.fill")
                    .font(.system(size: sz(22), weight: .bold))
                    .foregroundStyle(Theme.red)
                Text("Restaurar backup da BSL")
                    .font(.system(size: sz(22), weight: .heavy))
                    .foregroundStyle(Theme.text)
            }

            if loadingManifest {
                HStack { ProgressView().tint(Theme.red); Text("Procurando backup…").foregroundStyle(Theme.muted) }
            } else if let manifest {
                Text("**\(manifest.label)** · \(ByteCountFormatter.string(fromByteCount: Int64(manifest.totalSize), countStyle: .file))\nTraz o Kanban com todas as conversas, as respostas rápidas com áudios, vídeos e imagens, as categorias e as anotações. Substitui o que está no app agora.")
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)

                TextField("Código (ex.: ABCDE-FGHJK-LMNPQ-RSTUV)", text: $code)
                    .font(.system(size: sz(20), weight: .bold, design: .monospaced))
                    .textInputAutocapitalization(.characters)
                    .disableAutocorrection(true)
                    .padding(sz(12))
                    .background(Theme.panelRaised)
                    .clipShape(RoundedRectangle(cornerRadius: sz(10)))
                    .disabled(running)

                if running {
                    VStack(alignment: .leading, spacing: sz(6)) {
                        ProgressView(value: fraction).tint(Theme.red)
                        Text(status).font(.system(size: sz(13))).foregroundStyle(Theme.muted)
                        Text("Deixe o app aberto até terminar.").font(.caption).foregroundStyle(Theme.muted)
                    }
                }
            } else {
                Text("Nenhum backup encontrado na nuvem. Confira a internet e tente de novo.")
                    .foregroundStyle(Theme.muted)
            }

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.red)
                    .font(.system(size: sz(14), weight: .semibold))
            }

            Spacer(minLength: 0)

            HStack {
                Button("Agora não") {
                    if let manifest { dismissedId = manifest.id }
                    dismiss()
                }
                .buttonStyle(DarkButtonStyle())
                .disabled(running)
                Spacer()
                Button {
                    start()
                } label: {
                    Label("Restaurar", systemImage: "arrow.down.circle.fill")
                }
                .buttonStyle(RedButtonStyle())
                .disabled(running || manifest == nil || BSLBackup.normalize(code).count != 20)
                .opacity(running || manifest == nil || BSLBackup.normalize(code).count != 20 ? 0.5 : 1)
            }
        }
        .padding(sz(24))
        .frame(minWidth: sz(520), minHeight: sz(380))
        .background(Theme.panel)
        .interactiveDismissDisabled(running)
        .task { await loadManifest() }
    }

    private func loadManifest() async {
        loadingManifest = true
        manifest = try? await BSLBackup.fetchManifest()
        loadingManifest = false
    }

    private func start() {
        guard let manifest else { return }
        running = true
        errorMessage = nil
        status = "Começando…"
        fraction = 0
        let media = store.mediaURL
        let typed = code
        Task {
            do {
                let data = try await BSLBackup.restore(code: typed, manifest: manifest, mediaDirectory: media) { message, value in
                    status = message
                    fraction = value
                }
                store.replaceAll(with: data)
                restoredId = manifest.id
                let cards = data.columns.reduce(0) { $0 + $1.cards.count }
                toasts.show("Backup restaurado: \(data.replies.count) respostas, \(data.columns.count) colunas, \(cards) conversas")
                running = false
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                running = false
            }
        }
    }
}

extension BSLBackup {
    /// Mostra a tela de restaurar na abertura do app enquanto houver um backup novo não restaurado.
    static func shouldOffer(restoredId: String, dismissedId: String) async -> Bool {
        guard let manifest = try? await fetchManifest() else { return false }
        return manifest.id != restoredId && manifest.id != dismissedId
    }
}
