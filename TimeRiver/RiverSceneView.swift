import SwiftUI
import WebKit

/// The same offline scene used by test/index.html, with its demo controls hidden.
struct RiverSceneView: UIViewRepresentable {
    let progress: Double

    func makeCoordinator() -> Coordinator { Coordinator(progress: progress) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.addUserScript(
            WKUserScript(
                source: "document.documentElement.classList.add('embedded')",
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.isUserInteractionEnabled = false

        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.progress = progress
        context.coordinator.update(webView)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var progress: Double
        private var ready = false

        init(progress: Double) { self.progress = progress }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            ready = true
            update(webView)
        }

        func update(_ webView: WKWebView) {
            guard ready else { return }
            webView.evaluateJavaScript("window.setRiverProgress(\(progress))", completionHandler: nil)
        }
    }
}
