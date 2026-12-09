import SwiftUI

@main
struct BSLCRMApp: App {
    @StateObject private var store = DataStore()
    @StateObject private var whatsapp = WhatsAppController()
    @StateObject private var quote = QuoteController()
    @StateObject private var toasts = ToastCenter()
    @StateObject private var navigation = AppNavigation()
    @StateObject private var portal = PortalController()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(whatsapp)
                .environmentObject(quote)
                .environmentObject(toasts)
                .environmentObject(navigation)
                .environmentObject(portal)
                .environmentObject(ReplyRunner.shared)
                .preferredColorScheme(.dark)
                .tint(Theme.red)
        }
        .onChange(of: scenePhase) { phase in
            if phase != .active { store.saveNow() }
        }
    }
}

enum AppSection: String, CaseIterable, Identifiable {
    case whatsapp, kanban, replies, quote, portal, settings
    var id: String { rawValue }

    var title: String {
        switch self {
        case .whatsapp: return "WhatsApp"
        case .kanban: return "Kanban"
        case .replies: return "Respostas"
        case .quote: return "Orçamento"
        case .portal: return "Cadastro"
        case .settings: return "Ajustes"
        }
    }

    var symbol: String {
        switch self {
        case .whatsapp: return "message.fill"
        case .kanban: return "rectangle.split.3x1.fill"
        case .replies: return "bolt.fill"
        case .quote: return "doc.richtext.fill"
        case .portal: return "building.columns.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

@MainActor
final class AppNavigation: ObservableObject {
    @Published var section: AppSection = .whatsapp
}
