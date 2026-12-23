import SwiftUI
import WebKit

/// Adapts a web-based plugin (HTML/CSS/JS in a .nookwidget bundle) to the
/// NookWidget protocol so it can be registered and rendered like any built-in widget.
struct WebWidgetAdapter: NookWidget {

    let pluginIdentifier: WidgetIdentifier
    let pluginSize: WidgetSize
    let bundleURL: URL
    let bridge: WebWidgetBridge
    let hasSettingsPage: Bool

    var identifier: WidgetIdentifier { pluginIdentifier }
    var size: WidgetSize { pluginSize }

    func body(context: WidgetContext) -> some View {
        WebWidgetHost(bundleURL: bundleURL, bridge: bridge)
            .onChange(of: context.availableWidth) { _, width in
                bridge.updateContext(
                    isExpanded: context.isExpanded,
                    width: width,
                    height: context.availableHeight
                )
            }
            .onChange(of: context.availableHeight) { _, height in
                bridge.updateContext(
                    isExpanded: context.isExpanded,
                    width: context.availableWidth,
                    height: height
                )
            }
    }

    func settingsView() -> some View {
        Group {
            if hasSettingsPage {
                WebWidgetSettingsHost(bundleURL: bundleURL, bridge: bridge)
            } else {
                EmptyView()
            }
        }
    }

    func liveActivityView(context: WidgetContext) -> some View {
        EmptyView()
    }

    func onActivate() {
        bridge.dispatchEvent("activate")
    }

    func onDeactivate() {
        bridge.dispatchEvent("deactivate")
    }
}

// MARK: - Settings Host

/// Separate WKWebView for the widget's settings.html page.
private struct WebWidgetSettingsHost: NSViewRepresentable {
    let bundleURL: URL
    let bridge: WebWidgetBridge

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let bridgeScript = WKUserScript(
            source: WebWidgetBridge.bridgeScript,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        config.userContentController.addUserScript(bridgeScript)
        config.userContentController.add(bridge, name: "nookkit")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")

        let settingsURL = bundleURL.appendingPathComponent("settings.html")
        if FileManager.default.fileExists(atPath: settingsURL.path) {
            webView.loadFileURL(settingsURL, allowingReadAccessTo: bundleURL)
        }

        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {}
}
