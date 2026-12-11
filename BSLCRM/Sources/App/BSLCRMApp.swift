import SwiftUI

@main
struct BSLCRMApp: App {
    @StateObject private var store = DataStore()
    @StateObject private var whatsapp = WhatsAppController()
    @StateObject private var quote = QuoteController()
    @StateObject private var toasts = ToastCenter()
    @StateObject private var navigation = AppNavigation()
    @StateObject private var videos = VideoLibrary()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(whatsapp)
                .environmentObject(quote)
                .environmentObject(toasts)
                .environmentObject(navigation)
                .environmentObject(videos)
                .environmentObject(ReplyRunner.shared)
                .preferredColorScheme(.dark)
                .tint(Theme.red)
        }
    }
}

enum AppSection: String, CaseIterable, Identifiable {
    case whatsapp, kanban, reports, replies, quote, videos, portal, orders, settings
    var id: String { rawValue }

    /// Abas do menu da esquerda (Ajustes fica embaixo). O Kanban saiu do menu: não está em uso.
    static let menu: [AppSection] = allCases.filter { $0 != .settings && $0 != .kanban }

    var title: String {
        switch self {
        case .whatsapp: return "WhatsApp"
        case .kanban: return "Kanban"
        case .reports: return "Relatórios"
        case .replies: return "Respostas"
        case .quote: return "Orçamento"
        case .videos: return "Vídeos"
        case .portal: return "Cadastro"
        case .orders: return "Pedidos"
        case .settings: return "Ajustes"
        }
    }

    var symbol: String {
        switch self {
        case .whatsapp: return "message.fill"
        case .kanban: return "rectangle.split.3x1.fill"
        case .reports: return "chart.bar.fill"
        case .replies: return "bolt.fill"
        case .quote: return "doc.richtext.fill"
        case .videos: return "play.rectangle.fill"
        case .portal: return "building.columns.fill"
        case .orders: return "cart.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

@MainActor
final class AppNavigation: ObservableObject {
    @Published var section: AppSection = .whatsapp
}
