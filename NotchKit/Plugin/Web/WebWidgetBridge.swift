import AppKit
import WebKit
import os

/// Handles JavaScript ↔ Swift communication for web widgets.
///
/// JS → Swift: via `window.webkit.messageHandlers.nookkit.postMessage({ action, ... })`
/// Swift → JS: via `webView.evaluateJavaScript("nookkit._dispatch(...)")`
///
/// The bridge injects a `nookkit` global object into each WKWebView that provides
/// theme info, lifecycle callbacks, scoped storage, and (permission-gated) fetch.
final class WebWidgetBridge: NSObject, WKScriptMessageHandler {

    let identifier: String
    private let permissions: Set<String>
    private weak var webView: WKWebView?

    init(identifier: String, permissions: Set<String>) {
        self.identifier = identifier
        self.permissions = permissions
    }

    func attach(to webView: WKWebView) {
        self.webView = webView
    }

    // MARK: - Injected JavaScript

    /// The JS bootstrap code injected before any page content loads.
    /// Creates the `window.nookkit` API object.
    static var bridgeScript: String {
        """
        (function() {
            'use strict';

            // Internal callback registries
            const _callbacks = {
                activate: [],
                deactivate: [],
                resize: [],
                themeChange: []
            };

            // Promise-based message passing
            let _nextId = 1;
            const _pending = {};

            function _send(action, payload) {
                return new Promise((resolve, reject) => {
                    const id = _nextId++;
                    _pending[id] = { resolve, reject };
                    window.webkit.messageHandlers.nookkit.postMessage({
                        id: id,
                        action: action,
                        ...payload
                    });
                    // Timeout after 10s
                    setTimeout(() => {
                        if (_pending[id]) {
                            _pending[id].reject(new Error('Bridge timeout'));
                            delete _pending[id];
                        }
                    }, 10000);
                });
            }

            // Called by Swift to resolve/reject pending promises
            function _resolve(id, value) {
                if (_pending[id]) {
                    _pending[id].resolve(value);
                    delete _pending[id];
                }
            }
            function _reject(id, error) {
                if (_pending[id]) {
                    _pending[id].reject(new Error(error));
                    delete _pending[id];
                }
            }

            // Called by Swift to dispatch lifecycle events
            function _dispatch(event, data) {
                const cbs = _callbacks[event] || [];
                cbs.forEach(fn => { try { fn(data); } catch(e) { console.error('nookkit callback error:', e); } });
            }

            window.nookkit = {
                // Widget identity
                identifier: '',
                context: { isExpanded: false, availableWidth: 0, availableHeight: 0 },

                // Theme (set by Swift before page load)
                theme: { colorScheme: 'dark', accentColor: '#007AFF' },

                // Lifecycle callbacks
                onActivate: function(fn) { _callbacks.activate.push(fn); },
                onDeactivate: function(fn) { _callbacks.deactivate.push(fn); },
                onResize: function(fn) { _callbacks.resize.push(fn); },
                onThemeChange: function(fn) { _callbacks.themeChange.push(fn); },

                // Scoped persistent storage
                storage: {
                    get: function(key) { return _send('storageGet', { key: key }); },
                    set: function(key, value) { return _send('storageSet', { key: key, value: value }); },
                    remove: function(key) { return _send('storageRemove', { key: key }); }
                },

                // Network (permission-gated)
                fetch: function(url, options) { return _send('fetch', { url: url, options: options || {} }); },

                // Open URL in default browser
                openURL: function(url) { _send('openURL', { url: url }); },

                // Internal — used by Swift bridge
                _resolve: _resolve,
                _reject: _reject,
                _dispatch: _dispatch
            };
        })();
        """
    }

    // MARK: - WKScriptMessageHandler

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard let body = message.body as? [String: Any],
              let action = body["action"] as? String,
              let id = body["id"] as? Int else {
            return
        }

        switch action {
        case "storageGet":
            handleStorageGet(id: id, body: body)
        case "storageSet":
            handleStorageSet(id: id, body: body)
        case "storageRemove":
            handleStorageRemove(id: id, body: body)
        case "fetch":
            handleFetch(id: id, body: body)
        case "openURL":
            handleOpenURL(body: body)
            resolve(id: id, value: "null")
        default:
            reject(id: id, error: "Unknown action: \(action)")
        }
    }

    // MARK: - Storage

    private var storagePrefix: String { "plugin.\(identifier)." }

    private func handleStorageGet(id: Int, body: [String: Any]) {
        guard let key = body["key"] as? String else {
            reject(id: id, error: "Missing key")
            return
        }
        let value = UserDefaults.standard.object(forKey: storagePrefix + key)
        if let value {
            if let str = value as? String {
                resolve(id: id, value: "\"\(str.replacingOccurrences(of: "\"", with: "\\\""))\"")
            } else if let num = value as? NSNumber {
                resolve(id: id, value: "\(num)")
            } else {
                resolve(id: id, value: "null")
            }
        } else {
            resolve(id: id, value: "null")
        }
    }

    private func handleStorageSet(id: Int, body: [String: Any]) {
        guard let key = body["key"] as? String else {
            reject(id: id, error: "Missing key")
            return
        }
        let value = body["value"]
        UserDefaults.standard.set(value, forKey: storagePrefix + key)
        resolve(id: id, value: "true")
    }

    private func handleStorageRemove(id: Int, body: [String: Any]) {
        guard let key = body["key"] as? String else {
            reject(id: id, error: "Missing key")
            return
        }
        UserDefaults.standard.removeObject(forKey: storagePrefix + key)
        resolve(id: id, value: "true")
    }

    // MARK: - Network

    private func handleFetch(id: Int, body: [String: Any]) {
        guard permissions.contains("network") else {
            reject(id: id, error: "Network permission not granted")
            return
        }
        guard let urlString = body["url"] as? String,
              let url = URL(string: urlString) else {
            reject(id: id, error: "Invalid URL")
            return
        }

        let options = body["options"] as? [String: Any] ?? [:]
        var request = URLRequest(url: url)
        request.httpMethod = (options["method"] as? String)?.uppercased() ?? "GET"
        if let headers = options["headers"] as? [String: String] {
            for (key, value) in headers {
                request.setValue(value, forHTTPHeaderField: key)
            }
        }
        if let bodyStr = options["body"] as? String {
            request.httpBody = bodyStr.data(using: .utf8)
        }

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            DispatchQueue.main.async {
                if let error {
                    self?.reject(id: id, error: error.localizedDescription)
                    return
                }
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                let text = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                let escaped = text
                    .replacingOccurrences(of: "\\", with: "\\\\")
                    .replacingOccurrences(of: "\"", with: "\\\"")
                    .replacingOccurrences(of: "\n", with: "\\n")
                    .replacingOccurrences(of: "\r", with: "\\r")
                self?.resolve(id: id, value: "{ \"status\": \(status), \"text\": \"\(escaped)\" }")
            }
        }.resume()
    }

    // MARK: - Open URL

    private func handleOpenURL(body: [String: Any]) {
        guard let urlString = body["url"] as? String,
              let url = URL(string: urlString) else { return }
        NSWorkspace.shared.open(url)
    }

    // MARK: - Swift → JS

    func resolve(id: Int, value: String) {
        webView?.evaluateJavaScript("nookkit._resolve(\(id), \(value))")
    }

    func reject(id: Int, error: String) {
        let escaped = error.replacingOccurrences(of: "'", with: "\\'")
        webView?.evaluateJavaScript("nookkit._reject(\(id), '\(escaped)')")
    }

    func dispatchEvent(_ event: String, data: String = "null") {
        webView?.evaluateJavaScript("nookkit._dispatch('\(event)', \(data))")
    }

    func updateTheme(colorScheme: String, accentColor: String) {
        let js = """
        nookkit.theme = { colorScheme: '\(colorScheme)', accentColor: '\(accentColor)' };
        nookkit._dispatch('themeChange', nookkit.theme);
        """
        webView?.evaluateJavaScript(js)
    }

    func updateContext(isExpanded: Bool, width: CGFloat, height: CGFloat) {
        let js = """
        nookkit.context = { isExpanded: \(isExpanded), availableWidth: \(width), availableHeight: \(height) };
        nookkit._dispatch('resize', nookkit.context);
        """
        webView?.evaluateJavaScript(js)
    }

    func setIdentifier(_ id: String) {
        webView?.evaluateJavaScript("nookkit.identifier = '\(id)';")
    }
}
