import SwiftUI
import UIKit

/// A raiz só observa a navegação: dados, WhatsApp e avisos são observados pelas telas que usam,
/// para uma mudança pequena não redesenhar o app inteiro.
struct RootView: View {
    @EnvironmentObject private var navigation: AppNavigation
    /// Some da aba Cadastro/Pedidos há mais de 5 min: o site é descarregado para liberar memória.
    @State private var unloadTask: Task<Void, Never>?

    /// Menu da esquerda: escondido; aparece ao passar o mouse na borda esquerda
    /// (ou tocando na borda, sem mouse) e some quando o ponteiro sai.
    @State private var sidebarVisible = false
    @State private var revealedByTouch = false
    @State private var hideTask: Task<Void, Never>?
    @State private var offerRestore = false
    /// Abas com sites (Cadastro, Pedidos): carregam na primeira visita e depois ficam abertas.
    private let cccPortal = PortalController.ccc
    private let ordersPortal = PortalController.orders
    @State private var openedSites: Set<AppSection> = []
    /// Tamanho do app (Ajustes → Tamanho): muda a escala e redesenha as telas.
    @AppStorage(UIScale.key) private var uiScale = 1.0
    @AppStorage("bsl.restoredBackupId") private var restoredId = ""
    @AppStorage("bsl.dismissedBackupId") private var dismissedId = ""

    var body: some View {
        let _ = UIScale.apply(uiScale)
        ZStack(alignment: .leading) {
            ZStack {
                // WhatsApp e Orçamento ficam sempre carregados (só são escondidos),
                // para não perder a sessão nem o orçamento em andamento.
                WhatsAppScreen()
                    .opacity(navigation.section == .whatsapp ? 1 : 0)
                    .allowsHitTesting(navigation.section == .whatsapp)
                QuoteScreen()
                    .opacity(navigation.section == .quote ? 1 : 0)
                    .allowsHitTesting(navigation.section == .quote)
                siteTab(.portal, controller: cccPortal)
                siteTab(.orders, controller: ordersPortal)

                switch navigation.section {
                case .kanban: KanbanView().transition(.opacity)
                case .reports: ReportsScreen().transition(.opacity)
                case .replies: QuickRepliesView().transition(.opacity)
                case .videos: VideosScreen().transition(.opacity)
                case .settings: SettingsView().transition(.opacity)
                default: EmptyView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)

            if sidebarVisible && revealedByTouch {
                Color.black.opacity(0.25)
                    .ignoresSafeArea()
                    .onTapGesture { hideSidebar() }
                    .transition(.opacity)
            }

            // Faixa invisível na borda esquerda que revela o menu.
            Color.clear
                .frame(width: sz(8))
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .onHover { inside in if inside { showSidebar(touch: false) } }
                .onTapGesture { showSidebar(touch: true) }
                .ignoresSafeArea()

            if sidebarVisible {
                Sidebar(onSelect: hideSidebar)
                    .shadow(color: .black.opacity(0.5), radius: 16, x: 4)
                    .onHover { inside in
                        if inside { hideTask?.cancel() } else if !revealedByTouch { scheduleHide() }
                    }
                    .transition(.move(edge: .leading))
            }
        }
        .id(uiScale)
        .dynamicTypeSize(Self.typeSize(for: uiScale))
        .animation(.easeOut(duration: 0.18), value: sidebarVisible)
        .background(Theme.background.ignoresSafeArea())
        .overlay(alignment: .bottom) { ToastOverlay() }
        .background { AppBootstrap() }
        .task {
            offerRestore = await BSLBackup.shouldOffer(restoredId: restoredId, dismissedId: dismissedId)
        }
        .sheet(isPresented: $offerRestore) {
            RestoreBackupView()
        }
        .onChange(of: navigation.section) { section in
            unloadTask?.cancel()
            guard section != .portal && section != .orders, !openedSites.isEmpty else { return }
            unloadTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 300_000_000_000)
                guard !Task.isCancelled else { return }
                unloadHiddenSites()
            }
        }
        // Notificação em vez de scenePhase: trocar de app não redesenha a tela inteira.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            unloadHiddenSites()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            unloadHiddenSites()
        }
    }

    /// Descarrega os sites que não estão na tela (o login fica salvo; abrem de novo na próxima visita).
    private func unloadHiddenSites() {
        if navigation.section != .portal { cccPortal.unload(); openedSites.remove(.portal) }
        // Com o assistente lançando um pedido, a aba Pedidos fica carregada.
        if navigation.section != .orders && !OrderAgent.shared.running { ordersPortal.unload(); openedSites.remove(.orders) }
    }

    @ViewBuilder
    private func siteTab(_ section: AppSection, controller: PortalController) -> some View {
        if openedSites.contains(section) || navigation.section == section {
            PortalScreen(portal: controller, showsAgent: section == .orders)
                .opacity(navigation.section == section ? 1 : 0)
                .allowsHitTesting(navigation.section == section)
                .onAppear { openedSites.insert(section) }
        }
    }

    /// Textos do sistema (formulários, listas) acompanham o tamanho escolhido.
    static func typeSize(for scale: Double) -> DynamicTypeSize {
        switch scale {
        case ..<0.85: return .small
        case ..<0.95: return .medium
        case ..<1.05: return .large
        case ..<1.15: return .xLarge
        case ..<1.25: return .xxLarge
        default: return .xxxLarge
        }
    }

    private func showSidebar(touch: Bool) {
        hideTask?.cancel()
        revealedByTouch = touch
        sidebarVisible = true
    }

    private func hideSidebar() {
        hideTask?.cancel()
        sidebarVisible = false
        revealedByTouch = false
    }

    private func scheduleHide() {
        hideTask?.cancel()
        hideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            hideSidebar()
        }
    }
}

/// Avisos na parte de baixo da tela (só esta parte observa os avisos).
private struct ToastOverlay: View {
    @EnvironmentObject private var toasts: ToastCenter

    var body: some View {
        ZStack {
            if let toast = toasts.current {
                ToastView(toast: toast)
                    .padding(.bottom, sz(28))
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: toasts.current)
    }
}

/// Liga as peças do app na abertura e repassa os avisos do Orçamento. Não desenha nada.
private struct AppBootstrap: View {
    @EnvironmentObject private var videos: VideoLibrary
    @EnvironmentObject private var toasts: ToastCenter
    @EnvironmentObject private var quote: QuoteController
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var whatsapp: WhatsAppController

    var body: some View {
        Color.clear
            .onAppear {
                ReplyRunner.shared.configure(whatsapp: whatsapp, store: store, quote: quote, toasts: toasts)
                CRMSync.attach(store: store, whatsapp: whatsapp, toasts: toasts)
                ContactAutoSaver.shared.attach(store: store, whatsapp: whatsapp)
                ChatInsights.shared.attach(whatsapp)
                AudioTranscripts.shared.attach(whatsapp)
                scheduleBackup()
            }
            .onChange(of: quote.notice) { notice in
                if let notice {
                    toasts.show(notice)
                    quote.notice = nil
                }
            }
            // Fora da tela: grava o que mudou, para mídia tocando e solta as miniaturas da memória.
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
                store.saveInBackground()
                whatsapp.pauseMedia()
                videos.releaseMemory()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                scheduleBackup()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
                videos.releaseMemory()
            }
    }

    /// Backup automático do dia, 20 s depois de abrir (para não pesar na abertura).
    private func scheduleBackup() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            AutoBackup.shared.runIfDue(store: store)
        }
    }
}

private struct Sidebar: View {
    @EnvironmentObject private var navigation: AppNavigation
    @EnvironmentObject private var quote: QuoteController
    let onSelect: () -> Void

    var body: some View {
        VStack(spacing: sz(6)) {
            Text("BSL")
                .font(.system(size: sz(18), weight: .black))
                .foregroundStyle(.white)
                .frame(width: sz(52), height: sz(52))
                .background(Theme.redGradient)
                .clipShape(RoundedRectangle(cornerRadius: sz(14), style: .continuous))
                .padding(.top, sz(14))
                .padding(.bottom, sz(14))

            ForEach(AppSection.menu) { section in
                SidebarButton(section: section,
                              badge: section == .quote && (quote.lastImage != nil || quote.lastProposal != nil),
                              onSelect: onSelect)
            }
            Spacer()
            SidebarButton(section: .settings, badge: false, onSelect: onSelect)
                .padding(.bottom, sz(14))
        }
        .frame(width: sz(84))
        .background(Theme.sidebar.ignoresSafeArea())
        .overlay(alignment: .trailing) { Rectangle().fill(Theme.line).frame(width: sz(1)).ignoresSafeArea() }
    }
}

private struct SidebarButton: View {
    @EnvironmentObject private var navigation: AppNavigation
    let section: AppSection
    let badge: Bool
    let onSelect: () -> Void

    var body: some View {
        let selected = navigation.section == section
        Button {
            navigation.section = section
            onSelect()
        } label: {
            VStack(spacing: sz(5)) {
                Image(systemName: section.symbol)
                    .font(.system(size: sz(20), weight: .semibold))
                    .overlay(alignment: .topTrailing) {
                        if badge { Circle().fill(Theme.red).frame(width: sz(8), height: sz(8)).offset(x: 6, y: -3) }
                    }
                Text(section.title).font(.system(size: sz(11), weight: .semibold))
            }
            .foregroundStyle(selected ? .white : Theme.muted)
            .frame(width: sz(70), height: sz(60))
            .background(
                RoundedRectangle(cornerRadius: sz(12), style: .continuous)
                    .fill(selected ? AnyShapeStyle(Theme.redGradient) : AnyShapeStyle(Color.clear))
            )
        }
        .buttonStyle(.plain)
    }
}
