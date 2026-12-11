import WebKit

extension WKWebView {
    /// Executa JavaScript assíncrono (por padrão no mundo da página) e devolve o resultado (nil para null/undefined).
    /// O resultado é embrulhado num objeto para evitar falhas do WebKit com retornos vazios.
    func runAsyncJavaScript(_ body: String, arguments: [String: Any] = [:],
                            in world: WKContentWorld = .page) async throws -> Any? {
        let wrapped = "const __bslResult = await (async () => { \(body) })(); return { v: (__bslResult === undefined ? null : __bslResult) };"
        return try await withCheckedThrowingContinuation { continuation in
            callAsyncJavaScript(wrapped, arguments: arguments, in: nil, in: world) { result in
                switch result {
                case .success(let value):
                    let inner = (value as? [String: Any])?["v"]
                    continuation.resume(returning: inner is NSNull ? nil : inner)
                case .failure(let error):
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}
