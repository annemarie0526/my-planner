import SwiftUI
import WebKit

/// Shows the planner page (index.html) and passes its messages to the store.
struct PlannerWebView {
    let store: PlannerStore

    func makeCoordinator() -> Coordinator { Coordinator(store: store) }

    @MainActor
    private func makePage(_ coordinator: Coordinator) -> WKWebView {
        let settings = WKWebViewConfiguration()
        settings.userContentController.addScriptMessageHandler(coordinator, contentWorld: .page, name: "planner")
        let page = WKWebView(frame: .zero, configuration: settings)
        page.navigationDelegate = coordinator
        page.uiDelegate = coordinator
        page.underPageBackgroundColor = .init(red: 0.13, green: 0.16, blue: 0.23, alpha: 1)
        #if DEBUG
        page.isInspectable = true
        #endif
        #if os(iOS)
        page.scrollView.contentInsetAdjustmentBehavior = .never
        page.isOpaque = false
        page.backgroundColor = page.underPageBackgroundColor
        #endif
        store.add(page)
        Self.load(page)
        return page
    }

    fileprivate static func load(_ page: WKWebView) {
        guard let file = Bundle.main.url(forResource: "index", withExtension: "html") else { return }
        page.loadFileURL(file, allowingReadAccessTo: file.deletingLastPathComponent())
    }

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandlerWithReply, WKNavigationDelegate, WKUIDelegate {
        private let store: PlannerStore

        init(store: PlannerStore) { self.store = store }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) async -> (Any?, String?) {
            guard message.frameInfo.isMainFrame, let text = message.body as? String else { return (nil, "Unknown message") }
            return (await store.answer(text), nil)
        }

        /// The page itself stays put. Links to books open in the browser.
        func webView(_ page: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard let url = action.request.url, !url.isFileURL else { return .allow }
            if url.scheme == "https" { Browser.open(url) }
            return .cancel
        }

        func webView(_ page: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url, url.scheme == "https" { Browser.open(url) }
            return nil
        }

        /// The system can stop the page to free memory. Everything is saved, so it can simply open again.
        func webViewWebContentProcessDidTerminate(_ page: WKWebView) { PlannerWebView.load(page) }
    }
}

#if os(macOS)
extension PlannerWebView: NSViewRepresentable {
    func makeNSView(context: Context) -> WKWebView { makePage(context.coordinator) }
    func updateNSView(_ page: WKWebView, context: Context) {}
}

@MainActor enum Browser { static func open(_ url: URL) { NSWorkspace.shared.open(url) } }

@MainActor enum Clipboard {
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
#else
extension PlannerWebView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView { makePage(context.coordinator) }
    func updateUIView(_ page: WKWebView, context: Context) {}
}

@MainActor enum Browser { static func open(_ url: URL) { UIApplication.shared.open(url) } }

@MainActor enum Clipboard { static func copy(_ text: String) { UIPasteboard.general.string = text } }
#endif
