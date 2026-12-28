import SwiftUI
import TunnelKit
import WebKit

struct TunnelBrowserControls {
    var goBack: () -> Void = {}
    var reload: () -> Void = {}
    var loadURL: (URL) -> Void = { _ in }
    var pauseAllMedia: () -> Void = {}
}

struct TunnelWebView: UIViewRepresentable {
    let initialURL: URL
    let platform: TunnelPlatform
    let onBlockedNavigation: (_ reason: String, _ path: String) -> Void
    let onPageTelemetry: (_ urlString: String, _ title: String) -> Void
    let onControlsReady: (TunnelBrowserControls) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            platform: platform,
            onBlockedNavigation: onBlockedNavigation,
            onPageTelemetry: onPageTelemetry
        )
    }

    func makeUIView(context: Context) -> WKWebView {
        let controller = WKUserContentController()
        let stripperScript = WKUserScript(
            source: TunnelWebRules.domStripperScript(for: platform),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        controller.addUserScript(stripperScript)
        controller.add(context.coordinator, name: "tunnelTelemetry")

        let config = WKWebViewConfiguration()
        config.userContentController = controller
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = [.all]

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true

        let identifier = "tunnel.rules.\(platform.rawValue)"
        let ruleJSON = TunnelWebRules.contentRuleListJSON(for: platform)
        WKContentRuleListStore.default()?.compileContentRuleList(
            forIdentifier: identifier,
            encodedContentRuleList: ruleJSON
        ) { ruleList, _ in
            if let ruleList {
                DispatchQueue.main.async {
                    webView.configuration.userContentController.add(ruleList)
                }
            }
        }

        let controls = TunnelBrowserControls(
            goBack: { [weak webView] in
                if webView?.canGoBack == true {
                    webView?.goBack()
                }
            },
            reload: { [weak webView] in
                webView?.reload()
            },
            loadURL: { [weak webView] target in
                webView?.load(URLRequest(url: target))
            },
            pauseAllMedia: { [weak webView] in
                let js = "document.querySelectorAll('video, audio').forEach(el => { try { el.pause(); } catch(e) {} });"
                webView?.evaluateJavaScript(js, completionHandler: nil)
            }
        )
        DispatchQueue.main.async {
            onControlsReady(controls)
        }

        webView.load(URLRequest(url: initialURL))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.platform = platform
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "tunnelTelemetry")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var platform: TunnelPlatform
        let onBlockedNavigation: (_ reason: String, _ path: String) -> Void
        let onPageTelemetry: (_ urlString: String, _ title: String) -> Void

        init(
            platform: TunnelPlatform,
            onBlockedNavigation: @escaping (_ reason: String, _ path: String) -> Void,
            onPageTelemetry: @escaping (_ urlString: String, _ title: String) -> Void
        ) {
            self.platform = platform
            self.onBlockedNavigation = onBlockedNavigation
            self.onPageTelemetry = onPageTelemetry
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard navigationAction.targetFrame?.isMainFrame != false,
                  let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            switch TunnelWebRules.evaluateNavigation(url: url, for: platform) {
            case .allow:
                decisionHandler(.allow)
            case .block(let reason):
                let path = "\(url.host ?? "")\(url.path)"
                DispatchQueue.main.async {
                    self.onBlockedNavigation(reason, path)
                }
                decisionHandler(.cancel)
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            let urlString = webView.url?.absoluteString ?? ""
            let title = webView.title ?? ""
            DispatchQueue.main.async {
                self.onPageTelemetry(urlString, title)
            }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "tunnelTelemetry",
                  let payload = message.body as? [String: Any],
                  let type = payload["type"] as? String else {
                return
            }

            let urlString = payload["url"] as? String ?? ""
            let title = payload["title"] as? String ?? ""

            if type == "blocked_spa_route" {
                let reason = payload["reason"] as? String ?? "Blocked distraction route"
                let path = URL(string: urlString).map { "\($0.host ?? "")\($0.path)" } ?? urlString
                DispatchQueue.main.async {
                    self.onBlockedNavigation(reason, path)
                }
            } else if type == "page_changed" {
                DispatchQueue.main.async {
                    self.onPageTelemetry(urlString, title)
                }
            }
        }
    }
}
