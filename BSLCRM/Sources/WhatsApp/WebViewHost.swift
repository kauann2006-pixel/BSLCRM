import SwiftUI
import WebKit

/// Mostra uma WKWebView que já existe (criada pelo controlador), sem recriá-la.
/// `zoom` diminui ou aumenta a página: a WebView ganha uma área maior (ou menor) e é
/// escalada para caber, igual ao zoom de um navegador de computador.
/// (O `pageZoom` da WKWebView não muda nada no WhatsApp Web em modo computador no iPad.)
struct WebViewHost: UIViewRepresentable {
    let webView: WKWebView
    var zoom: Double = 1

    func makeUIView(context: Context) -> ZoomContainer {
        let container = ZoomContainer()
        container.backgroundColor = .clear
        container.clipsToBounds = true
        container.zoom = CGFloat(zoom)
        container.attach(webView)
        return container
    }

    func updateUIView(_ container: ZoomContainer, context: Context) {
        container.zoom = CGFloat(zoom)
        if webView.superview !== container { container.attach(webView) }
    }

    final class ZoomContainer: UIView {
        var zoom: CGFloat = 1 {
            didSet { if oldValue != zoom { setNeedsLayout() } }
        }
        private weak var webView: WKWebView?

        func attach(_ webView: WKWebView) {
            webView.removeFromSuperview()
            webView.translatesAutoresizingMaskIntoConstraints = true
            webView.pageZoom = 1
            addSubview(webView)
            self.webView = webView
            setNeedsLayout()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            guard let webView, webView.superview === self, bounds.width > 0, bounds.height > 0 else { return }
            let z = min(max(zoom, 0.4), 2)
            webView.transform = .identity
            webView.frame = CGRect(x: 0, y: 0, width: (bounds.width / z).rounded(), height: (bounds.height / z).rounded())
            webView.transform = CGAffineTransform(scaleX: z, y: z)
            webView.center = CGPoint(x: bounds.midX, y: bounds.midY)
        }
    }
}
