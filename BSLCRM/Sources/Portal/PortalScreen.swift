import SwiftUI
import WebKit

/// Site embutido numa aba (Cadastro: portal DF-e da SVRS; Pedidos: pedido.bsllight.com.br).
/// Logins ficam salvos no iPad como no Safari.
@MainActor
final class PortalController: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    static let cccURL = URL(string: "https://dfe-portal.svrs.rs.gov.br/Nfe/Ccc")!
    static let pedidosURL = URL(string: "https://pedido.bsllight.com.br/")!
    /// Abas de sites do app (uma de cada, durante toda a vida do app).
    static let ccc = PortalController(homeURL: cccURL)
    static let orders = PortalController(homeURL: pedidosURL)

    /// CNPJ a preencher quando a página terminar de carregar.
    private var pendingCNPJ: String?
    /// Resultado do preenchimento: true = achou o campo e preencheu.
    var onFill: ((Bool) -> Void)?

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
        if pendingCNPJ != nil { tryFillPending() }
    }

    /// Preenche o CNPJ no campo da página (procura um campo de CNPJ/documento visível).
    /// Se a página ainda está carregando, preenche quando terminar.
    func fill(cnpj: String) {
        pendingCNPJ = cnpj
        startIfNeeded()
        if !webView.isLoading { tryFillPending() }
    }

    private func tryFillPending() {
        guard let cnpj = pendingCNPJ else { return }
        let script = """
        const value = cnpjValue;
        const inputs = Array.from(document.querySelectorAll('input'))
          .filter(el => el.type !== 'hidden' && el.offsetParent !== null && !el.disabled && !el.readOnly);
        const score = el => {
          const text = [el.id, el.name, el.placeholder, el.getAttribute('aria-label'), el.title]
            .join(' ').toLowerCase();
          if (/cnpj/.test(text)) return 3;
          if (/documento|cpf.?cnpj|inscri/.test(text)) return 1;
          return 0;
        };
        const best = inputs.map(el => [score(el), el]).filter(p => p[0] > 0).sort((a, b) => b[0] - a[0])[0];
        if (!best) return false;
        const el = best[1];
        const setter = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
        el.focus();
        setter.call(el, value);
        el.dispatchEvent(new Event('input', { bubbles: true }));
        el.dispatchEvent(new Event('change', { bubbles: true }));
        return true;
        """
        Task { @MainActor in
            let filled = (try? await webView.runAsyncJavaScript(script, arguments: ["cnpjValue": cnpj]) as? Bool) ?? false
            pendingCNPJ = nil
            onFill?(filled)
        }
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
    /// Aba Pedidos: mostra o assistente (ChatGPT) que lança os pedidos.
    var showsAgent = false
    @AppStorage("bsl.pagesZoom") private var pagesZoom = 1.0
    @AppStorage("bsl.orderAgentOpen") private var agentOpen = false

    var body: some View {
        HStack(spacing: 0) {
            site
                .overlay(alignment: .topTrailing) {
                    if showsAgent && !agentOpen {
                        Button {
                            withAnimation(.easeOut(duration: 0.2)) { agentOpen = true }
                        } label: {
                            Label("Assistente", systemImage: "sparkles")
                                .font(.system(size: sz(14), weight: .bold))
                        }
                        .buttonStyle(RedButtonStyle(compact: true))
                        .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
                        .padding(sz(14))
                        .transition(.opacity)
                    }
                }
            if showsAgent && agentOpen {
                Rectangle().fill(Theme.line).frame(width: 1)
                OrderAgentPanel {
                    withAnimation(.easeOut(duration: 0.2)) { agentOpen = false }
                }
                .frame(width: sz(360))
                .transition(.move(edge: .trailing))
            }
        }
    }

    private var site: some View {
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
