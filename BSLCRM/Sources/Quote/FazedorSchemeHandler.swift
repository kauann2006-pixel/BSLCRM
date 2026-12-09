import Foundation
import WebKit

/// Serve os arquivos do Fazedor de Orçamento (pasta Fazedor do app) em bsl://localhost/
/// e responde às mesmas rotas /api/fazedor/* que o servidor local da versão Windows.
final class FazedorSchemeHandler: NSObject, WKURLSchemeHandler {
    private let root: URL = Bundle.main.resourceURL!.appendingPathComponent("Fazedor", isDirectory: true)
    private var photosRoot: URL { root.appendingPathComponent("fotos-produtos", isDirectory: true) }
    private static let gestorToken = "1234"
    private static let productsPrefix = "assets/proposal/products/"
    private static let rootSlot = "_root"
    private static let slots = ["front", "front-residencial", "front-publicitario", "front-igreja", "back", "structure", "modules"]
    private static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "webp"]

    private var configURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("BSLCRM", isDirectory: true)
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        return support.appendingPathComponent("fazedor-config.json")
    }

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        let request = urlSchemeTask.request
        guard let url = request.url else { return fail(urlSchemeTask, 400) }
        let path = (url.path.removingPercentEncoding ?? url.path).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let method = request.httpMethod ?? "GET"

        switch path {
        case "api/fazedor/sales":
            return json(urlSchemeTask, ["ok": false, "error": "O ranking de vendas está disponível só na versão Windows."])
        case "api/fazedor/product-images":
            return json(urlSchemeTask, productCatalog())
        case "api/fazedor/gestor-session":
            let ok = request.value(forHTTPHeaderField: "x-gestor-token") == Self.gestorToken
            return json(urlSchemeTask, ok ? ["ok": true] : ["ok": false, "error": "Código de acesso inválido"], status: ok ? 200 : 401)
        case "api/fazedor/config":
            if method == "POST" {
                guard request.value(forHTTPHeaderField: "x-gestor-token") == Self.gestorToken else {
                    return json(urlSchemeTask, ["ok": false, "error": "Não autorizado"], status: 401)
                }
                guard let body = request.httpBody, (try? JSONSerialization.jsonObject(with: body)) is [String: Any] else {
                    return json(urlSchemeTask, ["ok": false, "error": "Configuração inválida"], status: 400)
                }
                try? body.write(to: configURL, options: .atomic)
                return json(urlSchemeTask, ["ok": true])
            }
            let saved = (try? Data(contentsOf: configURL)) ?? Data("{}".utf8)
            return respond(urlSchemeTask, data: saved, mime: "application/json; charset=utf-8")
        default:
            break
        }

        var fileURL: URL
        if path.hasPrefix(Self.productsPrefix) {
            let segments = path.dropFirst(Self.productsPrefix.count).split(separator: "/").map(String.init)
            guard segments.count == 3 else { return fail(urlSchemeTask, 404) }
            fileURL = segments[1] == Self.rootSlot
                ? photosRoot.appendingPathComponent(segments[0]).appendingPathComponent(segments[2])
                : photosRoot.appendingPathComponent(segments[0]).appendingPathComponent(segments[1]).appendingPathComponent(segments[2])
        } else {
            fileURL = root.appendingPathComponent(path.isEmpty ? "index.html" : path)
        }
        // Impede sair da pasta do Fazedor.
        fileURL = fileURL.standardizedFileURL
        guard fileURL.path.hasPrefix(root.standardizedFileURL.path),
              let data = try? Data(contentsOf: fileURL) else { return fail(urlSchemeTask, 404) }
        respond(urlSchemeTask, data: data, mime: Self.mime(for: fileURL.pathExtension))
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {}

    // MARK: - Catálogo de fotos (mesma lógica do servidor do Windows)

    private func productCatalog() -> [String: [String: String]] {
        let fm = FileManager.default
        var catalog: [String: [String: String]] = [:]
        let products = (try? fm.contentsOfDirectory(atPath: photosRoot.path)) ?? []
        func images(in directory: URL) -> [String] {
            ((try? fm.contentsOfDirectory(atPath: directory.path)) ?? [])
                .filter { Self.imageExtensions.contains(($0 as NSString).pathExtension.lowercased()) }
                .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        }
        func encode(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? s }
        for product in products {
            let productURL = photosRoot.appendingPathComponent(product, isDirectory: true)
            var isDirectory: ObjCBool = false
            guard fm.fileExists(atPath: productURL.path, isDirectory: &isDirectory), isDirectory.boolValue else { continue }
            var slots: [String: String] = [:]
            if let first = images(in: productURL).first {
                slots["front"] = Self.productsPrefix + "\(encode(product))/\(Self.rootSlot)/\(encode(first))"
            }
            let entries = (try? fm.contentsOfDirectory(atPath: productURL.path)) ?? []
            for entry in entries where Self.slots.contains(entry.lowercased()) {
                if let first = images(in: productURL.appendingPathComponent(entry, isDirectory: true)).first {
                    slots[entry.lowercased()] = Self.productsPrefix + "\(encode(product))/\(encode(entry))/\(encode(first))"
                }
            }
            if !slots.isEmpty { catalog[product] = slots }
        }
        return catalog
    }

    // MARK: - Respostas

    private func json(_ task: WKURLSchemeTask, _ value: [String: Any], status: Int = 200) {
        let data = (try? JSONSerialization.data(withJSONObject: value)) ?? Data("{}".utf8)
        respond(task, data: data, mime: "application/json; charset=utf-8", status: status)
    }

    private func respond(_ task: WKURLSchemeTask, data: Data, mime: String, status: Int = 200) {
        guard let url = task.request.url,
              let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1",
                                             headerFields: ["Content-Type": mime, "Content-Length": "\(data.count)",
                                                            "Cache-Control": "no-store"]) else { return }
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    private func fail(_ task: WKURLSchemeTask, _ status: Int) {
        respond(task, data: Data("Arquivo não encontrado".utf8), mime: "text/plain; charset=utf-8", status: status)
    }

    private static func mime(for ext: String) -> String {
        switch ext.lowercased() {
        case "html": return "text/html; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "js": return "application/javascript; charset=utf-8"
        case "json": return "application/json; charset=utf-8"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "webp": return "image/webp"
        case "svg": return "image/svg+xml"
        case "woff2": return "font/woff2"
        case "ttf": return "font/ttf"
        default: return "application/octet-stream"
        }
    }
}
