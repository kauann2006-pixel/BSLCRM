import SwiftUI

struct RootView: View {
    @EnvironmentObject private var navigation: AppNavigation
    @EnvironmentObject private var toasts: ToastCenter
    @EnvironmentObject private var quote: QuoteController
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var whatsapp: WhatsAppController

    var body: some View {
        HStack(spacing: 0) {
            Sidebar()
            ZStack {
                // WhatsApp e Orçamento ficam sempre carregados (só são escondidos),
                // para não perder a sessão nem o orçamento em andamento.
                WhatsAppScreen()
                    .opacity(navigation.section == .whatsapp ? 1 : 0)
                    .allowsHitTesting(navigation.section == .whatsapp)
                QuoteScreen()
                    .opacity(navigation.section == .quote ? 1 : 0)
                    .allowsHitTesting(navigation.section == .quote)

                switch navigation.section {
                case .kanban: KanbanView().transition(.opacity)
                case .replies: QuickRepliesView().transition(.opacity)
                case .settings: SettingsView().transition(.opacity)
                default: EmptyView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
        }
        .background(Theme.background.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            if let toast = toasts.current {
                ToastView(toast: toast)
                    .padding(.bottom, 28)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: toasts.current)
        .onAppear {
            ReplyRunner.shared.configure(whatsapp: whatsapp, store: store, quote: quote, toasts: toasts)
        }
        .onChange(of: quote.notice) { notice in
            if let notice {
                toasts.show(notice)
                quote.notice = nil
            }
        }
    }
}

private struct Sidebar: View {
    @EnvironmentObject private var navigation: AppNavigation
    @EnvironmentObject private var quote: QuoteController

    var body: some View {
        VStack(spacing: 6) {
            Text("BSL")
                .font(.system(size: 18, weight: .black))
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(Theme.redGradient)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.top, 14)
                .padding(.bottom, 14)

            ForEach(AppSection.allCases.filter { $0 != .settings }) { section in
                SidebarButton(section: section,
                              badge: section == .quote && (quote.lastImage != nil || quote.lastProposal != nil))
            }
            Spacer()
            SidebarButton(section: .settings, badge: false)
                .padding(.bottom, 14)
        }
        .frame(width: 84)
        .background(Theme.sidebar.ignoresSafeArea())
        .overlay(alignment: .trailing) { Rectangle().fill(Theme.line).frame(width: 1).ignoresSafeArea() }
    }
}

private struct SidebarButton: View {
    @EnvironmentObject private var navigation: AppNavigation
    let section: AppSection
    let badge: Bool

    var body: some View {
        let selected = navigation.section == section
        Button {
            navigation.section = section
        } label: {
            VStack(spacing: 5) {
                Image(systemName: section.symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .overlay(alignment: .topTrailing) {
                        if badge { Circle().fill(Theme.red).frame(width: 8, height: 8).offset(x: 6, y: -3) }
                    }
                Text(section.title).font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(selected ? .white : Theme.muted)
            .frame(width: 70, height: 60)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selected ? AnyShapeStyle(Theme.redGradient) : AnyShapeStyle(Color.clear))
            )
        }
        .buttonStyle(.plain)
    }
}
