import WebKit

/// App-owned recommendation list. Only display data enters this document.
@MainActor
final class YouTubeHomeSurface: NSObject, WKNavigationDelegate {
    let view: WKWebView
    private let setup: String
    private let onReady: () -> Void
    private let onAction: (String, String) -> Void
    private let onFailure: () -> Void
    private(set) var ready = false

    init(embedded: Bool, onReady: @escaping () -> Void, onAction: @escaping (String, String) -> Void,
         onFailure: @escaping () -> Void) {
        self.onReady = onReady
        self.onAction = onAction
        self.onFailure = onFailure
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        view = WKWebView(frame: .zero, configuration: configuration)
        setup = "window.__rivoLocalHome=true;window.__rivoLauncherEmbedded=\(embedded);"
            + (embedded ? "window.__rivoLauncherNativeSwipe=true;" + LauncherWebAppearance.source : "")
            + AccessibleWebTheme.script + EasyYouTubePage.source
        super.init()
        view.overrideUserInterfaceStyle = .dark
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.navigationDelegate = self
        view.loadHTMLString("""
            <meta name="viewport" content="width=device-width,initial-scale=1">
            <meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src https://*.ytimg.com https://yt3.ggpht.com https://*.googleusercontent.com data:; style-src 'unsafe-inline'">
            <body></body>
            """, baseURL: nil)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webView.evaluateJavaScript(setup + "\n!!window.__rivoYouTubePrototype") { [weak self] result, _ in
            guard let self else { return }
            ready = result as? Bool == true
            if ready { onReady() } else { onFailure() }
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        if !ready && url.absoluteString == "about:blank" { decisionHandler(.allow); return }
        decisionHandler(.cancel)
        guard action.sourceFrame.isMainFrame, action.targetFrame?.isMainFrame == true else { return }
        if url.absoluteString == EasyYouTubePage.closeURL { onAction("close", ""); return }
        guard url.scheme == "rivo-home", url.host == "action" else { return }
        let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "value" }?.value
        onAction(String(url.path.dropFirst()), value ?? "")
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { onFailure() }
}
