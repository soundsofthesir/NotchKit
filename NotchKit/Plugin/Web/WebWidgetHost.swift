import SwiftUI
import WebKit

// MARK: - Scroll-Transparent WKWebView

/// WKWebView subclass that forwards scroll events to the parent scroll view
/// instead of consuming them. Widget content should not scroll independently —
/// the nook grid owns horizontal scrolling. Also converts vertical mouse-wheel
/// scrolling to horizontal so regular mice can scroll the nook.
final class PassthroughWebView: WKWebView {

    private var mouseWheelScrollsHorizontally: Bool {
        UserDefaults.standard.object(forKey: "mouseWheelScrollsHorizontally") as? Bool ?? true
    }

    override func scrollWheel(with event: NSEvent) {
        // Regular mouse wheel: convert vertical → horizontal
        if mouseWheelScrollsHorizontally,
           event.isMouseWheelScroll,
           abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX),
           let converted = event.convertedToHorizontalScroll() {
            nextResponder?.scrollWheel(with: converted)
            return
        }

        // Forward all scroll events to the next responder (the nook scroll view)
        nextResponder?.scrollWheel(with: event)
    }
}

// MARK: - Web Widget Host

/// NSViewRepresentable that hosts a WKWebView for rendering web-based widgets.
/// Loads `index.html` from a plugin bundle directory and injects the nookkit JS bridge.
struct WebWidgetHost: NSViewRepresentable {

    let bundleURL: URL
    let bridge: WebWidgetBridge

    func makeNSView(context: Context) -> WKWebView {
        let signposter = NotchSignposts.signposter
        let interval = signposter.beginInterval("Web Widget", id: signposter.makeSignpostID(), "\(bridge.identifier, privacy: .public)")
        defer { signposter.endInterval("Web Widget", interval) }

        let config = WKWebViewConfiguration()

        // Inject the bridge JS before any page content loads
        let bridgeScript = WKUserScript(
            source: WebWidgetBridge.bridgeScript,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        config.userContentController.addUserScript(bridgeScript)
        config.userContentController.add(bridge, name: "nookkit")

        // Suppress scrollbars and bounce — widget fills its container
        config.preferences.isElementFullscreenEnabled = false

        let webView = PassthroughWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")  // Transparent background
        webView.allowsMagnification = false

        bridge.attach(to: webView)

        // Load index.html from the plugin bundle
        let indexURL = bundleURL.appendingPathComponent("index.html")
        if FileManager.default.fileExists(atPath: indexURL.path) {
            webView.loadFileURL(indexURL, allowingReadAccessTo: bundleURL)
        }

        // Set the widget identifier on the JS side after load
        bridge.setIdentifier(bridge.identifier)

        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        // Theme and context updates are pushed via the bridge
    }
}
