import SwiftUI
import WebKit

/// Site embutido numa aba (Cadastro: portal DF-e da SVRS; Pedidos: pedido.bsllight.com.br).
/// Logins ficam salvos no iPad como no Safari.
@MainActor
final class PortalController: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    static let cccURL = URL(string: "https://dfe-portal.svrs.rs.gov.br/Nfe/Ccc")!
    static let pedidosURL = URL(string: "https://pedido.bsllight.com.br/")!

    let homeURL: URL

    @Published private(set) var isLoading = true
    @Published private(set) var canGoBack = false
    @Published private(set) var canGoForward = false
    let webView: WKWebView
    private var started = false

    init(homeURL: URL) {
        self.homeURL = homeURL
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.defaultWebpagePreferences.preferredContentMode = .desktop
        let web = WKWebView(frame: .zero, configuration: configuration)
        web.allowsBackForwardNavigationGestures = true
        web.isOpaque = false
        web.backgroundColor = UIColor(Theme.background)
        webView = web
        super.init()
        web.navigationDelegate = self
        web.uiDelegate = self
    }

    /// Só carrega o site na primeira vez que a aba é aberta.
    func startIfNeeded() {
        guard !started else { return }
        started = true
        webView.load(URLRequest(url: homeURL))
    }

    /// Libera a memória do site (ele volta a carregar quando a aba for aberta de novo; o login fica salvo).
    func unload() {
        guard started else { return }
        started = false
        webView.stopLoading()
        webView.load(URLRequest(url: URL(string: "about:blank")!))
    }

    func home() { webView.load(URLRequest(url: homeURL)) }
    func reload() {
        if webView.url == nil { home() } else { webView.reload() }
    }

    private func refresh() {
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
        refresh()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        refresh()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        refresh()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        refresh()
    }

    // Janelas novas (target=_blank, login gov.br) abrem na própria aba.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard started else { return }
        reload()
    }
}

struct PortalScreen: View {
    @ObservedObject var portal: PortalController
    @AppStorage("bsl.pagesZoom") private var pagesZoom = 1.0

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            WebViewHost(webView: portal.webView, zoom: pagesZoom)
            if portal.isLoading {
                ProgressView()
                    .tint(Theme.red)
                    .padding(sz(12))
                    .background(Theme.panel.opacity(0.9))
                    .clipShape(Circle())
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
            }
            HStack(spacing: sz(2)) {
                control("chevron.backward", enabled: portal.canGoBack) { portal.webView.goBack() }
                control("chevron.forward", enabled: portal.canGoForward) { portal.webView.goForward() }
                control("arrow.clockwise", enabled: true) { portal.reload() }
                control("house.fill", enabled: true) { portal.home() }
            }
            .padding(sz(4))
            .background(Theme.panel.opacity(0.95))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Theme.line))
            .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
            .padding(sz(16))
        }
        .onAppear {
            portal.startIfNeeded()
        }
    }

    private func control(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: sz(15), weight: .semibold))
                .foregroundStyle(enabled ? Theme.text : Theme.muted.opacity(0.4))
                .frame(width: sz(38), height: sz(34))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}
