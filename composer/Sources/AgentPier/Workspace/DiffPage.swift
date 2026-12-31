import SwiftUI
import WebKit

/// Shows diffs with the library "@pierre/diffs", which is in the app: see
/// `composer/diff-viewer`. The page loads nothing and can open nothing.
@MainActor
@Observable
final class DiffPage: NSObject, WKNavigationDelegate {
    private struct Content: Equatable {
        let file: String
        let patches: [String]
    }
    /// The diffs cannot be drawn.
    private(set) var failed = false
    /// Something can be seen.
    private(set) var shown = false
    @ObservationIgnored private(set) lazy var view = makeView()
    @ObservationIgnored private var ready = false
    @ObservationIgnored private var content: Content?

    private static let script: String? = {
        var file = Bundle.main.resourceURL?.appending(path: "DiffViewer/viewer.js")
        #if DEBUG
        // `swift run` has no app bundle.
        if file.map({ !FileManager.default.fileExists(atPath: $0.path) }) ?? true {
            file = URL(filePath: #filePath).appending(path: "../../../../Support/DiffViewer/viewer.js").standardizedFileURL
        }
        #endif
        return file.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }()

    private static var page: String {
        var page = ""
        NSApp.effectiveAppearance.performAsCurrentDrawingAppearance { page = pageInCurrentLook }
        return page
    }

    private static var pageInCurrentLook: String {
        func css(_ colour: Color, _ opacity: Double = 1) -> String {
            let colour = NSColor(colour).usingColorSpace(.sRGB) ?? .black
            let parts = [colour.redComponent, colour.greenComponent, colour.blueComponent].map { String(Int(($0 * 255).rounded())) }
            return "rgb(\(parts.joined(separator: " ")) / \(colour.alphaComponent * opacity))"
        }
        typealias Palette = Theme.Palette
        let scheme = NSAppearance.currentDrawing().bestMatch(from: [.aqua, .darkAqua]) == .aqua ? "light" : "dark"
        // The policy leaves out every address, so text from a file cannot load anything.
        return """
        <!doctype html><html lang="en"><head><meta charset="utf-8">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
        <style>
        :root { color-scheme: \(scheme);
          --app-background: \(css(Palette.windowBackground)); --diffs-bg-context-override: \(css(Palette.windowBackground));
          --diffs-bg-separator-override: \(css(Palette.elevated)); --diffs-fg-number-override: \(css(Palette.textMuted));
          --diffs-addition-color-override: \(css(Palette.success)); --diffs-deletion-color-override: \(css(Palette.error));
          --diffs-font-family: "JetBrains Mono", ui-monospace, monospace; --diffs-font-size: 11px; --diffs-line-height: 18px; --diffs-tab-size: 4; }
        html, body { margin: 0; height: 100%; background: \(css(Palette.windowBackground)); }
        #root { height: 100%; overflow: auto; }
        </style></head><body><div id="root"></div></body></html>
        """
    }

    private func makeView() -> WKWebView {
        let options = WKWebViewConfiguration()
        options.websiteDataStore = .nonPersistent()
        // The window of the self-check is off the screen, where WebKit draws no frames.
        if CommandLine.arguments.contains("--self-check") {
            options.userContentController.addUserScript(WKUserScript(
                source: "window.requestAnimationFrame = work => setTimeout(() => work(performance.now()), 5); window.cancelAnimationFrame = clearTimeout",
                injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        if let script = Self.script {
            options.userContentController.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        } else {
            failed = true
        }
        let view = WKWebView(frame: .zero, configuration: options)
        view.navigationDelegate = self
        NotificationCenter.default.addObserver(self, selector: #selector(lookChanged), name: Theme.lookDidChange, object: nil)
        view.allowsMagnification = false
        view.loadHTMLString(Self.page, baseURL: nil)
        return view
    }

    /// The place in the text stays while the file does.
    func show(_ file: ChangedFile) {
        let new = Content(file: file.id, patches: file.patches)
        guard new != content else { return }
        content = new
        _ = view
        draw()
    }

    private func draw() {
        guard ready, let content else { return }
        Task {
            do {
                _ = try await view.callAsyncJavaScript("return showDiffs(file, patches)", arguments: ["file": content.file, "patches": content.patches], contentWorld: .page)
                if content == self.content { (failed, shown) = (false, true) }
            } catch {
                if content == self.content { failed = true }
            }
        }
    }

    func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
        ready = true
        draw()
    }

    func webView(_ view: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        action.navigationType == .other && action.request.url?.absoluteString == "about:blank" ? .allow : .cancel
    }

    func webViewWebContentProcessDidTerminate(_ view: WKWebView) { reload() }

    @objc private func lookChanged() { reload() }

    private func reload() {
        (ready, shown) = (false, false)
        view.loadHTMLString(Self.page, baseURL: nil)
    }
}
