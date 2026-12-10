import Foundation
import WebKit
import SwiftUI
import UIKit

/// Arquivo gerado pelo Fazedor e pronto para colar numa conversa.
struct QuoteOutput: Equatable {
    var data: Data
    var mime: String
    var fileName: String
    var createdAt: Date

    var isPDF: Bool { mime == "application/pdf" }
}

/// Roda o Fazedor de Orçamento BSL (HTML/JS) dentro do app, em bsl://localhost/.
/// Substitui as funções do Windows (salvar, copiar, PDF) por versões do iPad e
/// guarda o último orçamento/proposta para o botão "Colar orçamento" do WhatsApp.
@MainActor
final class QuoteController: NSObject, ObservableObject {
    @Published private(set) var lastImage: QuoteOutput?
    @Published private(set) var lastProposal: QuoteOutput?
    @Published var notice: String?

    let webView: WKWebView
    static let startURL = URL(string: "bsl://localhost/index.html")!

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.setURLSchemeHandler(FazedorSchemeHandler(), forURLScheme: "bsl")
        let controller = WKUserContentController()
        if let url = Bundle.main.url(forResource: "fazedor-shim", withExtension: "js", subdirectory: "Web"),
           let source = try? String(contentsOf: url, encoding: .utf8) {
            controller.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart,
                                                  forMainFrameOnly: true, in: .page))
        }
        configuration.userContentController = controller
        let web = WKWebView(frame: .zero, configuration: configuration)
        web.isOpaque = false
        web.backgroundColor = UIColor(Theme.background)
        if #available(iOS 16.4, *) { web.isInspectable = true }
        webView = web
        super.init()
        controller.addScriptMessageHandler(FazedorMessageHandler(self), contentWorld: .page, name: "fazedor")
        web.navigationDelegate = self
        web.load(URLRequest(url: Self.startURL))
    }

    func reload() { webView.load(URLRequest(url: Self.startURL)) }

    struct QuoteError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Gera agora a imagem do orçamento montado na aba Orçamento.
    func renderCurrentQuoteImage() async throws -> QuoteOutput {
        do {
            let value = try await webView.runAsyncJavaScript("return await window.__bslRenderQuoteImage();")
            guard let base64 = value as? String, let data = Data(base64Encoded: base64), !data.isEmpty else {
                throw QuoteError(message: "Não foi possível gerar a imagem do orçamento.")
            }
            let output = QuoteOutput(data: data, mime: "image/png",
                                     fileName: "orcamento-bsl-\(Int(Date().timeIntervalSince1970)).png", createdAt: Date())
            lastImage = output
            return output
        } catch let error as QuoteError {
            throw error
        } catch {
            let message = ((error as NSError).userInfo["WKJavaScriptExceptionMessage"] as? String)?
                .replacingOccurrences(of: "Error: ", with: "")
            throw QuoteError(message: message ?? "Abra a aba Orçamento e monte o orçamento antes de colar.")
        }
    }

    /// Valor total, modelo e medida do orçamento montado agora (nil se não houver).
    func currentSummary() async -> QuoteInfo? {
        guard let dict = try? await webView.runAsyncJavaScript(
            "return window.__bslQuoteSummary ? window.__bslQuoteSummary() : null;") as? [String: Any] else { return nil }
        let value = (dict["total"] as? Double) ?? (dict["total"] as? NSNumber)?.doubleValue ?? 0
        guard value > 0 else { return nil }
        let model = (dict["model"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let size = (dict["size"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        return QuoteInfo(value: value, model: model, size: size, sentAt: Date())
    }

    // MARK: - Mensagens do Fazedor

    fileprivate func handle(_ body: [String: Any]) async -> Any? {
        typealias Reply = [String: Any]
        let action = body["action"] as? String ?? ""
        switch action {
        case "version":
            return Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""

        case "copyPng":
            guard let data = decode(body["base64"]) else { return ["ok": false, "error": "Imagem inválida."] as Reply }
            lastImage = QuoteOutput(data: data, mime: "image/png", fileName: "orcamento-bsl.png", createdAt: Date())
            if let image = UIImage(data: data) { UIPasteboard.general.image = image }
            notice = "Orçamento pronto! Na conversa, toque em \"Colar orçamento\"."
            return ["ok": true] as Reply

        case "saveFile":
            guard let data = decode(body["base64"]) else { return ["ok": false, "error": "Arquivo inválido."] as Reply }
            let ext = (body["extension"] as? String) ?? "png"
            let name = Self.fileName(body["name"] as? String, ext: ext)
            let output = QuoteOutput(data: data, mime: ext == "pdf" ? "application/pdf" : "image/png",
                                     fileName: name, createdAt: Date())
            if output.isPDF { lastProposal = output } else { lastImage = output }
            let shared = await share(data: data, fileName: name)
            return shared ? (["ok": true, "filePath": name] as Reply) : (["canceled": true] as Reply)

        case "proposalPdf":
            let data = await renderProposalPDF()
            guard !data.isEmpty else { return ["ok": false, "error": "Não foi possível gerar o PDF."] as Reply }
            let name = Self.fileName(body["name"] as? String, ext: "pdf")
            lastProposal = QuoteOutput(data: data, mime: "application/pdf", fileName: name, createdAt: Date())
            notice = "Proposta pronta! Na conversa, toque em \"Colar orçamento\" → Proposta em PDF."
            return ["ok": true, "filePath": name] as Reply

        case "share":
            guard let data = decode(body["base64"]) else { return ["ok": false] as Reply }
            let shared = await share(data: data, fileName: Self.fileName(body["name"] as? String, ext: "json"))
            return shared ? (["ok": true] as Reply) : (["canceled": true] as Reply)

        default:
            return nil
        }
    }

    private func decode(_ value: Any?) -> Data? {
        guard let text = value as? String else { return nil }
        return Data(base64Encoded: text)
    }

    private static func fileName(_ suggested: String?, ext: String) -> String {
        var name = (suggested ?? "orcamento-bsl").trimmingCharacters(in: .whitespacesAndNewlines)
        name = name.replacingOccurrences(of: "/", with: "-")
        if name.isEmpty { name = "orcamento-bsl" }
        if !name.lowercased().hasSuffix("." + ext) { name += "." + ext }
        return name
    }

    /// Abre a folha de compartilhar do iPad com o arquivo.
    func share(data: Data, fileName: String) async -> Bool {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do { try data.write(to: url, options: .atomic) } catch { return false }
        return await withCheckedContinuation { continuation in
            let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            activity.completionWithItemsHandler = { _, completed, _, _ in continuation.resume(returning: completed) }
            guard let presenter = UIApplication.shared.topViewController else {
                continuation.resume(returning: false)
                return
            }
            activity.popoverPresentationController?.sourceView = presenter.view
            activity.popoverPresentationController?.sourceRect = CGRect(x: presenter.view.bounds.midX, y: 80, width: 1, height: 1)
            presenter.present(activity, animated: true)
        }
    }

    /// Gera o PDF A4 da proposta com o CSS de impressão do Fazedor.
    private func renderProposalPDF() async -> Data {
        let page = CGRect(x: 0, y: 0, width: 595.28, height: 841.89)
        let renderer = UIPrintPageRenderer()
        renderer.addPrintFormatter(webView.viewPrintFormatter(), startingAtPageAt: 0)
        renderer.setValue(NSValue(cgRect: page), forKey: "paperRect")
        renderer.setValue(NSValue(cgRect: page), forKey: "printableRect")
        let output = NSMutableData()
        UIGraphicsBeginPDFContextToData(output, page, nil)
        renderer.prepare(forDrawingPages: NSRange(location: 0, length: renderer.numberOfPages))
        for index in 0..<renderer.numberOfPages {
            UIGraphicsBeginPDFPage()
            renderer.drawPage(at: index, in: UIGraphicsGetPDFContextBounds())
        }
        UIGraphicsEndPDFContext()
        if renderer.numberOfPages > 0 { return output as Data }
        // Alternativa: captura da página inteira.
        return (try? await webView.pdf(configuration: WKPDFConfiguration())) ?? Data()
    }
}

extension QuoteController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = navigationAction.request.url, url.scheme == "http" || url.scheme == "https" {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { reload() }
}

/// Recebe as mensagens do fazedor-shim.js e devolve a resposta para a Promise do JS.
@MainActor
final class FazedorMessageHandler: NSObject, WKScriptMessageHandlerWithReply {
    weak var target: QuoteController?
    init(_ target: QuoteController) { self.target = target }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        let body = message.body as? [String: Any] ?? [:]
        Task { @MainActor [weak target] in
            guard let target else { replyHandler(nil, "Aplicativo indisponível"); return }
            let result = await target.handle(body)
            replyHandler(result, nil)
        }
    }
}

extension UIApplication {
    /// Controlador visível no topo (para apresentar folhas e alertas).
    var topViewController: UIViewController? {
        let scenes = connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first { $0.isKeyWindow } ?? scenes.first?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}
