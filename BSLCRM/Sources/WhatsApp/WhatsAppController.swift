import Foundation
import WebKit
import SwiftUI

/// Mantém o WhatsApp Web aberto (uma única WKWebView durante toda a vida do app)
/// e oferece as funções do bridge.js para o resto do app.
@MainActor
final class WhatsAppController: NSObject, ObservableObject {
    @Published private(set) var isReady = false
    @Published private(set) var isAuthenticated = false
    @Published private(set) var activeChat: ActiveChat?
    @Published private(set) var isLoading = true
    /// Zoom da página do WhatsApp (1 = 100%). Salvo no iPad.
    @Published var zoom: Double {
        didSet {
            // Atribuir dentro do didSet não chama o didSet de novo.
            if !Self.zoomRange.contains(zoom) {
                zoom = min(max(zoom, Self.zoomRange.lowerBound), Self.zoomRange.upperBound)
            }
            webView.pageZoom = CGFloat(zoom)
            UserDefaults.standard.set(zoom, forKey: Self.zoomKey)
        }
    }
    static let zoomRange = 0.5...1.3
    static let defaultZoom = 0.8
    private static let zoomKey = "bsl.whatsappZoom"

    func zoomIn() { zoom = (zoom * 20 + 1).rounded() / 20 }
    func zoomOut() { zoom = (zoom * 20 - 1).rounded() / 20 }

    let webView: WKWebView

    /// Safari do macOS: o WhatsApp Web só abre a versão completa para navegadores de computador.
    static let desktopUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.1 Safari/605.1.15"
    static let homeURL = URL(string: "https://web.whatsapp.com/")!

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.defaultWebpagePreferences.preferredContentMode = .desktop
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        let controller = WKUserContentController()
        for name in ["wa-js", "bridge"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "js", subdirectory: "Web"),
               let source = try? String(contentsOf: url, encoding: .utf8) {
                controller.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentEnd,
                                                      forMainFrameOnly: true, in: .page))
            }
        }
        configuration.userContentController = controller
        let web = WKWebView(frame: .zero, configuration: configuration)
        web.customUserAgent = Self.desktopUserAgent
        web.allowsBackForwardNavigationGestures = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.isOpaque = false
        web.backgroundColor = UIColor(Theme.background)
        if #available(iOS 16.4, *) { web.isInspectable = true }
        let savedZoom = UserDefaults.standard.object(forKey: Self.zoomKey) as? Double ?? Self.defaultZoom
        web.pageZoom = CGFloat(savedZoom)
        webView = web
        zoom = savedZoom
        super.init()
        controller.add(WeakMessageHandler(self), contentWorld: .page, name: "bsl")
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.load(URLRequest(url: Self.homeURL))
    }

    func reload() {
        isReady = false
        activeChat = nil
        isLoading = true
        webView.load(URLRequest(url: Self.homeURL))
    }

    /// Sai do WhatsApp (apaga a sessão salva no iPad).
    func logout() async {
        let store = WKWebsiteDataStore.default()
        let records = await store.dataRecords(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes())
        let whatsapp = records.filter { $0.displayName.contains("whatsapp") }
        await store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), for: whatsapp)
        isAuthenticated = false
        reload()
    }

    // MARK: - Chamadas ao bridge.js

    struct BridgeError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    @discardableResult
    func call(_ function: String, _ arguments: [String: Any] = [:]) async throws -> Any? {
        do {
            return try await webView.runAsyncJavaScript(
                "if (!window.BSL) { throw new Error('O WhatsApp ainda está carregando.'); } return await window.BSL[fn](args);",
                arguments: ["fn": function, "args": arguments])
        } catch {
            throw BridgeError(message: Self.readable(error))
        }
    }

    private static func readable(_ error: Error) -> String {
        let nsError = error as NSError
        if let message = nsError.userInfo["WKJavaScriptExceptionMessage"] as? String {
            return message.replacingOccurrences(of: "Error: ", with: "")
        }
        return error.localizedDescription
    }

    func openChat(id: String) async throws {
        try await call("openChat", ["id": ChatKey.whatsappId(id)])
    }

    func refreshActiveChat() async {
        guard let value = try? await call("activeChat") else { return }
        updateActiveChat(from: value)
    }

    func sendText(chatId: String, text: String, typingSeconds: Double = 0) async throws {
        try await call("sendText", ["chatId": chatId, "text": text, "typingSeconds": typingSeconds])
    }

    /// Envia um arquivo (Data) como mídia.
    func sendFile(chatId: String, data: Data, mime: String, kind: String, caption: String? = nil,
                  filename: String? = nil, typingSeconds: Double = 0) async throws {
        let dataURL = "data:\(mime);base64," + data.base64EncodedString()
        var args: [String: Any] = ["chatId": chatId, "dataUrl": dataURL, "kind": kind, "mimetype": mime,
                                   "typingSeconds": typingSeconds]
        if let caption, !caption.isEmpty { args["caption"] = caption }
        if let filename { args["filename"] = filename }
        try await call("sendFile", args)
    }

    func sendContact(chatId: String, contactId: String, name: String?) async throws {
        try await call("sendContact", ["chatId": chatId, "contactId": contactId, "name": name ?? ""])
    }

    func typing(chatId: String, seconds: Double, recording: Bool) async throws {
        try await call("typing", ["chatId": chatId, "seconds": seconds, "recording": recording])
    }

    func markUnread(chatId: String) async throws { try await call("markUnread", ["chatId": chatId]) }
    func unpin(chatId: String) async throws { try await call("unpin", ["chatId": chatId]) }

    func labels(chatId: String, add: [String] = [], remove: [String] = [], removeAll: Bool = false) async throws {
        try await call("labels", ["chatId": chatId, "add": add, "remove": remove, "removeAll": removeAll])
    }

    // MARK: - Eventos

    fileprivate func handle(message: Any) {
        guard let body = message as? [String: Any], let type = body["type"] as? String else { return }
        switch type {
        case "ready":
            isReady = true
            isLoading = false
            isAuthenticated = (body["authenticated"] as? Bool) ?? isAuthenticated
        case "auth":
            isAuthenticated = (body["authenticated"] as? Bool) ?? false
            if !isAuthenticated { activeChat = nil }
        case "activeChat":
            updateActiveChat(from: body["chat"])
        default:
            break
        }
    }

    private func updateActiveChat(from value: Any?) {
        guard let dict = value as? [String: Any], let id = dict["id"] as? String else {
            activeChat = nil
            return
        }
        activeChat = ActiveChat(id: id,
                                phone: dict["phone"] as? String,
                                lid: dict["lid"] as? String,
                                name: (dict["name"] as? String) ?? "",
                                isGroup: (dict["isGroup"] as? Bool) ?? false)
        isAuthenticated = true
    }
}

extension WhatsAppController: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // Links externos (sites, mapas) abrem no Safari; o WhatsApp fica no app.
        if let url = navigationAction.request.url, navigationAction.targetFrame?.isMainFrame ?? false,
           let host = url.host, !host.hasSuffix("whatsapp.com"), !host.hasSuffix("whatsapp.net"),
           url.scheme == "https" || url.scheme == "http" {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        // target=_blank
        if let url = navigationAction.request.url { UIApplication.shared.open(url) }
        return nil
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        reload()
    }

    @available(iOS 15.0, *)
    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(origin.host.hasSuffix("whatsapp.com") ? .grant : .prompt)
    }
}

/// Evita ciclo de referência entre WKUserContentController e o controlador.
@MainActor
final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WhatsAppController?
    init(_ target: WhatsAppController) { self.target = target }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.handle(message: message.body)
    }
}
