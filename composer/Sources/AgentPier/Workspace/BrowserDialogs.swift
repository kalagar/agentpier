import AppKit
import WebKit

/// The dialogs and file choosers of a page, as sheets. WebKit shows none by itself.
extension BrowserPage {
    func webView(
        _ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable () -> Void
    ) {
        ask(message, from: frame, cancel: false) { _ in completionHandler() }
    }

    func webView(
        _ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable (Bool) -> Void
    ) {
        ask(message, from: frame) { completionHandler($0) }
    }

    func webView(
        _ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable (String?) -> Void
    ) {
        let field = NSTextField(string: defaultText ?? "")
        field.frame = NSRect(x: 0, y: 0, width: 230, height: 24)
        field.setAccessibilityLabel(prompt)
        ask(prompt, from: frame, field: field) { completionHandler($0 ? field.stringValue : nil) }
    }

    func webView(
        _ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable ([URL]?) -> Void
    ) {
        guard cancelled == nil, let window = windowForSheet else { return completionHandler(nil) }
        let panel = NSOpenPanel()
        panel.message =
            "\(Self.site(of: frame)) asks for a \(parameters.allowsDirectories ? "folder" : "file")."
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.canChooseFiles = !parameters.allowsDirectories
        panel.beginSheetModal(for: window) { completionHandler($0 == .OK ? panel.urls : nil) }
    }

    /// Nil while the page is not on screen, or behind something of the app: its
    /// question would appear over that. A sheet would also reopen a closed window.
    private var windowForSheet: NSWindow? {
        guard shown, let window = view.window, window.isVisible, window.attachedSheet == nil,
            NSApp.modalWindow == nil,
            !(window.childWindows ?? []).contains(where: { $0 is OverlayPanel })
        else { return nil }
        return window
    }

    private static func site(of frame: WKFrameInfo) -> String {
        let origin = frame.securityOrigin
        guard !origin.host.isEmpty else { return "This page" }
        return origin.port == 0 ? origin.host : "\(origin.host):\(origin.port)"
    }

    /// So many that the buttons stay on the screen.
    private static func shortened(_ message: String) -> String {
        String(
            message.prefix(2000).split(
                maxSplits: 20, omittingEmptySubsequences: false, whereSeparator: \.isNewline
            ).prefix(20).joined(separator: "\n"))
    }

    /// Names the site, so that a page cannot speak for AgentPier. Without a
    /// window for the sheet, the page gets "Cancel".
    private func ask(
        _ message: String, from frame: WKFrameInfo, cancel: Bool = true, field: NSTextField? = nil,
        then answer: @escaping (Bool) -> Void
    ) {
        if cancelled != nil {
            cancelled?.append(Self.shortened(message))
            return answer(false)
        }
        guard !isSilenced, let window = windowForSheet else { return answer(false) }
        let alert = NSAlert()
        alert.messageText = "\(Self.site(of: frame)) says"
        alert.informativeText = Self.shortened(message)
        alert.addButton(withTitle: "OK")
        if cancel { alert.addButton(withTitle: "Cancel") }
        if let field {
            alert.accessoryView = field
            alert.window.initialFirstResponder = field
        }
        // A page can ask without end: the user can stop that, and ⌘Q still works.
        alert.showsSuppressionButton = hasAsked
        alert.suppressionButton?.title = "Show no more dialogs from this page"
        alert.window.preventsApplicationTerminationWhenModal = false
        hasAsked = true
        alert.beginSheetModal(for: window) { [weak self] response in
            if alert.suppressionButton?.state == .on { self?.isSilenced = true }
            answer(response == .alertFirstButtonReturn)
        }
    }
}
