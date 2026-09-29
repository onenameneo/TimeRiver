import SwiftUI
import WebKit

/// Offline scene; water growth and ambient movement have independent clocks.
struct RiverSceneView: UIViewRepresentable {
    let progress: Double
    var scrollProgress: Double = 0
    var active = true
    var reducedMotion = false

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.addUserScript(WKUserScript(
            source: "document.documentElement.classList.add('embedded')",
            injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.scrollView.isScrollEnabled = false
        view.isUserInteractionEnabled = false
        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            view.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        context.coordinator.value = self
        context.coordinator.update(view)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var value: RiverSceneView?
        private var ready = false
        private var lastProgress: Double?
        private var lastPresentation = ""
        func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
            ready = true
            update(view)
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--preview-diagnostics") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    view.evaluateJavaScript("JSON.stringify({progress,target,clock,sceneActive,embedded,camera,W,H,cls:document.documentElement.className,body:(b=>({h:b.getBoundingClientRect().height,css:getComputedStyle(b).height}))(document.body),main:(m=>({h:m.getBoundingClientRect().height,css:getComputedStyle(m).height}))(document.querySelector('main')),scene:(s=>({h:s.getBoundingClientRect().height,css:getComputedStyle(s).height,display:getComputedStyle(s).display}))(document.querySelector('.scene'))})") { result, error in
                        let message = "native=\(String(describing: self.value)) webviewFrame=\(view.frame) result=\(String(describing: result)) error=\(String(describing: error))"
                        try? message.write(toFile: NSTemporaryDirectory() + "river-scene.txt", atomically: true, encoding: .utf8)
                    }
                }
            }
            #endif
        }
        func update(_ view: WKWebView) {
            guard ready, let value else { return }
            if lastProgress != value.progress {
                lastProgress = value.progress
                view.evaluateJavaScript("window.setRiverProgress(\(value.progress))", completionHandler: nil)
            }
            let presentation = "window.setRiverPresentation(\(String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), value.scrollProgress)),\(value.active),\(value.reducedMotion))"
            if presentation != lastPresentation {
                lastPresentation = presentation
                view.evaluateJavaScript(presentation, completionHandler: nil)
            }
        }
    }
}
