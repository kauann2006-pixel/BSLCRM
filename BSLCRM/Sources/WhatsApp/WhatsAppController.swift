import Foundation
import WebKit
import SwiftUI
import Combine

/// Mantém o WhatsApp Web aberto (uma única WKWebView durante toda a vida do app)
/// e oferece as funções do bridge.js para o resto do app.
@MainActor
final class WhatsAppController: NSObject, ObservableObject {
    @Published private(set) var isReady = false
    @Published private(set) var isAuthenticated = false
    @Published private(set) var activeChat: ActiveChat?
    @Published private(set) var isLoading = true
    /// Arquivo (PDF, documento…) aberto no WhatsApp, mostrado no visualizador do iPad.
    @Published var previewFile: URL?
    /// A tela saiu do WhatsApp Web (ex.: abriu um arquivo ou página): mostra "Voltar ao WhatsApp".
    @Published private(set) var isOffWhatsApp = false
    private var downloadDestinations: [ObjectIdentifier: URL] = [:]
    /// Zoom da página do WhatsApp (1 = 100%). Salvo no iPad.
    @Published var zoom: Double {
        didSet {
            // Atribuir dentro do didSet não chama o didSet de novo.
            if !Self.zoomRange.contains(zoom) {
                zoom = min(max(zoom, Self.zoomRange.lowerBound), Self.zoomRange.upperBound)
            }
            UserDefaults.standard.set(zoom, forKey: Self.zoomKey)
        }
    }
    static let zoomRange = 0.5...1.3
    static let defaultZoom = 0.8
    private static let zoomKey = "bsl.whatsappZoom"

    func zoomIn() { zoom = (zoom * 20 + 1).rounded() / 20 }
    func zoomOut() { zoom = (zoom * 20 - 1).rounded() / 20 }

    let webView: WKWebView

    /// Mensagem nova numa conversa (enviada ou recebida).
    struct MessageEvent {
        let chatId: String
        let fromMe: Bool
        let kind: String
    }
    let messages = PassthroughSubject<MessageEvent, Never>()
    /// Mensagem recebida de alguém que não está nos contatos.
    struct NewLead {
        let chat: ActiveChat
        let pushname: String
    }
    let newLeads = PassthroughSubject<NewLead, Never>()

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
        webView = web
        zoom = savedZoom
        super.init()
        controller.add(WeakMessageHandler(self), contentWorld: .page, name: "bsl")
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.load(URLRequest(url: Self.homeURL))
    }

    /// Volta para a conversa quando algum arquivo ou página tomou a tela.
    func backToWhatsApp() {
        if webView.canGoBack, webView.backForwardList.backList.contains(where: { $0.url.host == Self.homeURL.host }) {
            webView.goBack()
        } else {
            reload()
        }
    }

    /// Para áudios e vídeos tocando na página (ao sair do app).
    func pauseMedia() {
        webView.evaluateJavaScript("document.querySelectorAll('audio,video').forEach(m => { try { m.pause() } catch (e) {} })")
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
    /// Envia um arquivo. Ele vai para a página em pedaços (um texto único de dezenas de MB travava
    /// e derrubava áudios e vídeos longos) e lá vira um arquivo de verdade antes de ir para o WhatsApp.
    /// - Parameters:
    ///   - ptt: áudio como mensagem de voz (só OGG/Opus chega certo assim).
    ///   - waveform: deixar o WhatsApp Web desenhar as barrinhas do áudio (pesado em áudio longo).
    func sendFile(chatId: String, data: Data, mime: String, kind: String, caption: String? = nil,
                  filename: String? = nil, typingSeconds: Double = 0,
                  ptt: Bool = true, waveform: Bool = true) async throws {
        let upload = UUID().uuidString
        do {
            try await sendChunks(of: data, upload: upload)
            var args: [String: Any] = ["chatId": chatId, "upload": upload, "kind": kind, "mimetype": mime,
                                       "typingSeconds": typingSeconds, "ptt": ptt, "waveform": waveform]
            if let caption, !caption.isEmpty { args["caption"] = caption }
            if let filename { args["filename"] = filename }
            try await call("sendFile", args)
        } catch {
            _ = try? await call("dropUpload", ["id": upload])
            throw error
        }
    }

    /// Pedaços de 768 KB (múltiplo de 3: cada um vira base64 sem "=" no meio).
    private func sendChunks(of data: Data, upload: String) async throws {
        let size = 786_432
        var offset = data.startIndex
        repeat {
            try Task.checkCancellation()
            let end = min(offset + size, data.endIndex)
            let part = data[offset..<end].base64EncodedString()
            try await call("putChunk", ["id": upload, "part": part])
            offset = end
        } while offset < data.endIndex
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

    struct WALabel: Identifiable, Hashable {
        let id: String
        let name: String
        let color: String?
    }

    /// Etiquetas do WhatsApp Business (vazio no WhatsApp comum).
    func listLabels() async throws -> [WALabel] {
        let raw = try await call("listLabels") as? [[String: Any]] ?? []
        return raw.compactMap { item in
            guard let id = item["id"] as? String else { return nil }
            return WALabel(id: id, name: item["name"] as? String ?? "", color: item["color"] as? String)
        }
    }

    func createLabel(name: String) async throws -> WALabel {
        guard let item = try await call("createLabel", ["name": name]) as? [String: Any],
              let id = item["id"] as? String else { throw BridgeError(message: "O WhatsApp não criou a etiqueta.") }
        return WALabel(id: id, name: item["name"] as? String ?? name, color: item["color"] as? String)
    }

    /// Salva o contato no WhatsApp como "Nome Sobrenome" (o sobrenome é o segmento).
    func saveContact(chatId: String, name: String, surname: String?) async throws {
        var args: [String: Any] = ["chatId": chatId, "name": name]
        if let surname, !surname.isEmpty { args["surname"] = surname }
        try await call("saveContact", args)
    }

    /// Mensagem da conversa (para áudios e CNPJ).
    struct ChatMessage: Identifiable, Hashable {
        let id: String
        let fromMe: Bool
        let type: String
        let text: String
        let date: Date
        let duration: Double
        var isAudio: Bool { type == "ptt" || type == "audio" }
    }

    func recentMessages(chatId: String, count: Int = 40) async throws -> [ChatMessage] {
        let raw = try await call("recentMessages", ["chatId": chatId, "count": count]) as? [[String: Any]] ?? []
        return raw.compactMap { item in
            guard let id = item["id"] as? String else { return nil }
            return ChatMessage(id: id, fromMe: item["fromMe"] as? Bool ?? false, type: item["type"] as? String ?? "",
                               text: item["text"] as? String ?? "",
                               date: Date(timeIntervalSince1970: (item["t"] as? Double) ?? 0),
                               duration: (item["duration"] as? Double) ?? 0)
        }
    }

    func downloadMedia(messageId: String) async throws -> (data: Data, mime: String) {
        guard let item = try await call("downloadMedia", ["msgId": messageId]) as? [String: Any],
              let base64 = item["base64"] as? String, let data = Data(base64Encoded: base64), !data.isEmpty else {
            throw BridgeError(message: "Não consegui baixar o áudio.")
        }
        return (data, item["mime"] as? String ?? "audio/ogg")
    }

    /// Nome do perfil do WhatsApp do contato ("" se não tiver).
    func profileName(chatId: String) async -> String {
        (try? await call("profileName", ["chatId": chatId]) as? String) ?? ""
    }

    func isMyContact(chatId: String) async -> Bool {
        (try? await call("isMyContact", ["chatId": chatId]) as? Bool) ?? false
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
        case "message":
            if let chatId = body["chatId"] as? String {
                messages.send(MessageEvent(chatId: chatId, fromMe: body["fromMe"] as? Bool ?? false,
                                           kind: body["kind"] as? String ?? ""))
            }
        case "newLead":
            if let chat = Self.chat(from: body["chat"]), !chat.isGroup {
                newLeads.send(NewLead(chat: chat, pushname: body["pushname"] as? String ?? ""))
            }
        default:
            break
        }
    }

    private static func chat(from value: Any?) -> ActiveChat? {
        guard let dict = value as? [String: Any], let id = dict["id"] as? String else { return nil }
        return ActiveChat(id: id,
                          phone: dict["phone"] as? String,
                          lid: dict["lid"] as? String,
                          name: (dict["name"] as? String) ?? "",
                          isGroup: (dict["isGroup"] as? Bool) ?? false)
    }

    private func updateActiveChat(from value: Any?) {
        guard let chat = Self.chat(from: value) else {
            activeChat = nil
            return
        }
        activeChat = chat
        isAuthenticated = true
    }
}

extension WhatsAppController: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        updateOffWhatsApp()
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        updateOffWhatsApp()
    }

    private func updateOffWhatsApp() {
        isOffWhatsApp = webView.url.map { $0.host != Self.homeURL.host } ?? false
    }

    /// Arquivos do WhatsApp (blob:/data: ou mídia do whatsapp.net) não podem tomar a tela:
    /// viram download e abrem no visualizador do iPad, que tem botão para fechar.
    private func isFileURL(_ url: URL) -> Bool {
        if url.scheme == "blob" || url.scheme == "data" { return true }
        if let host = url.host, host.hasSuffix("whatsapp.net") { return true }
        return false
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else { return decisionHandler(.allow) }
        let mainFrame = navigationAction.targetFrame?.isMainFrame ?? false
        if mainFrame, isFileURL(url) || navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }
        // Links externos (sites, mapas) abrem no Safari; o WhatsApp fica no app.
        if mainFrame, let host = url.host, !host.hasSuffix("whatsapp.com"), !host.hasSuffix("whatsapp.net"),
           url.scheme == "https" || url.scheme == "http" {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        let url = navigationResponse.response.url
        let isAttachment = (navigationResponse.response as? HTTPURLResponse)?
            .value(forHTTPHeaderField: "Content-Disposition")?.lowercased().hasPrefix("attachment") ?? false
        if navigationResponse.isForMainFrame,
           isAttachment || !navigationResponse.canShowMIMEType || url.map({ $0.host != Self.homeURL.host }) ?? false,
           url.map({ isFileURL($0) || navigationResponse.response.mimeType == "application/pdf" || isAttachment }) ?? false {
            decisionHandler(.download)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        // target=_blank: arquivo do WhatsApp abre no visualizador; site abre no Safari.
        guard let url = navigationAction.request.url else { return nil }
        if isFileURL(url) {
            webView.startDownload(using: navigationAction.request) { [weak self] download in
                download.delegate = self
            }
        } else if url.scheme == "https" || url.scheme == "http" {
            UIApplication.shared.open(url)
        }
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

extension WhatsAppController: WKDownloadDelegate {
    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("whatsapp-arquivos", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var name = suggestedFilename.isEmpty ? "arquivo" : suggestedFilename
        if (name as NSString).pathExtension.isEmpty, response.mimeType == "application/pdf" { name += ".pdf" }
        let destination = folder.appendingPathComponent(name)
        downloadDestinations[ObjectIdentifier(download)] = destination
        completionHandler(destination)
    }

    func downloadDidFinish(_ download: WKDownload) {
        if let url = downloadDestinations.removeValue(forKey: ObjectIdentifier(download)) {
            previewFile = url
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloadDestinations.removeValue(forKey: ObjectIdentifier(download))
        print("Falha ao abrir arquivo do WhatsApp:", error)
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
