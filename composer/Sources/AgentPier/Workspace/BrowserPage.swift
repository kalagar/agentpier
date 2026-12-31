import AppKit
import Observation
import WebKit

/// The page of one browser tab. It lives outside the SwiftUI views, so it stays
/// as it is while another tab is in front.
@MainActor
@Observable
final class BrowserPage: NSObject, WKNavigationDelegate, WKUIDelegate {
    /// Sign-ins last, in AgentPier's own folder. The self-check keeps nothing.
    private static let storage: WKWebsiteDataStore =
        CommandLine.arguments.contains("--self-check") ? .nonPersistent() : .default()

    /// The last address that was asked for or shown. Nil in a new tab, and
    /// after text that is not an address. Always http or https.
    private(set) var address: URL?
    /// Such text.
    private var rejected = ""
    /// Why there is no page.
    private(set) var failure: String?
    private(set) var loading = false
    /// The page can be seen. While the next one loads, the last one stays.
    private(set) var shown = false
    /// Something was loaded since the tab was opened or restored.
    private(set) var opened = false
    private(set) var canGoForward = false
    private var hasEarlier = false
    private var title = ""

    @ObservationIgnored private(set) lazy var view = makeView()
    @ObservationIgnored private var changes: [NSKeyValueObservation] = []
    /// An older one that ends later says nothing about the page.
    @ObservationIgnored private var navigation: WKNavigation?
    /// It has not ended yet.
    var navigating: Bool { navigation != nil }
    /// Another document is on its way, and the one before it is still there.
    /// A change within a page never sets it.
    @ObservationIgnored private(set) var uncommitted = false
    /// Of the page in the web view, seen or not. `view.url` can already be the next one.
    @ObservationIgnored private var pageURL: URL?

    /// The elements that the agent's last read numbered, and the next free number.
    @ObservationIgnored var elements: [Int: String] = [:]
    @ObservationIgnored var nextElement = 1
    /// While the agent clicks or types: the dialogs that were cancelled. Nil asks the user.
    @ObservationIgnored var cancelled: [String]?

    /// For `ask`: the page showed a dialog, and the user wants no more of them.
    @ObservationIgnored var hasAsked = false
    @ObservationIgnored var isSilenced = false
    /// The user loads a page, which may ask again. Until it is there, the last one can still run.
    @ObservationIgnored private var asksAnew = false

    init(address: String? = nil) {
        super.init()
        self.address = address.flatMap(Self.url)
    }

    /// For the address field.
    var text: String { address.map(Self.short) ?? rejected }
    var name: String { shown && !title.isEmpty ? title : text.isEmpty ? "New page" : text }
    /// Without a password that was typed in the address.
    var savedAddress: String? {
        guard let address, var parts = URLComponents(url: address, resolvingAgainstBaseURL: false)
        else { return nil }
        (parts.user, parts.password) = (nil, nil)
        return parts.string
    }
    var canGoBack: Bool { hasEarlier || hidesPage }
    /// The last page is still there, behind the reason why another one failed.
    private var hidesPage: Bool {
        !shown && !loading && pageURL.map { $0 != address } ?? false
    }

    // MARK: Addresses

    /// `localhost` and addresses with a port get http, others https.
    static func url(_ entered: String) -> URL? {
        let text = entered.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasScheme =
            text.range(
                of: "^[a-z][a-z0-9+.-]*://", options: [.regularExpression, .caseInsensitive]) != nil
        guard var parts = URLComponents(string: hasScheme ? text : "http://\(text)"),
            ["http", "https"].contains(parts.scheme?.lowercased()),
            let host = parts.host, !host.isEmpty, !host.contains(where: \.isWhitespace)
        else { return nil }
        if !hasScheme, parts.port == nil, host.lowercased() != "localhost" {
            parts.scheme = "https"
        }
        if parts.path.isEmpty { parts.path = "/" }
        return parts.url
    }

    /// Without the scheme where entering the rest gives the same address.
    static func short(_ url: URL) -> String {
        let full = url.absoluteString
        guard let scheme = full.range(of: "://") else { return full }
        var rest = String(full[scheme.upperBound...])
        if url.path() == "/", url.query() == nil, url.fragment() == nil, rest.hasSuffix("/") {
            rest.removeLast()
        }
        return Self.url(rest) == url ? rest : full
    }

    private static func web(_ url: URL?) -> URL? {
        ["http", "https"].contains(url?.scheme?.lowercased()) ? url : nil
    }

    // MARK: Actions

    /// Loads what the user typed, or shows why it cannot.
    func enter(_ text: String) {
        guard let url = Self.url(text) else {
            navigation = nil
            if opened { view.stopLoading() }
            (address, rejected) = (nil, text)
            fail("“\(text)” is not a web address. Check the address.")
            return
        }
        open(url)
    }

    /// A restored tab loads its address once it is on screen.
    func appear() {
        if !opened, let address { open(address) }
    }

    private func open(_ url: URL) {
        failure = nil
        opened = true
        asksAnew = true
        // A local app changes all the time, so a stored copy is checked first.
        navigation = view.load(URLRequest(url: url, cachePolicy: .reloadRevalidatingCacheData))
        address = url
    }

    func reload() {
        asksAnew = true
        if shown { navigation = view.reload() } else if let address { open(address) }
    }

    func stop() {
        if opened { view.stopLoading() }
    }

    func goBack() {
        guard hidesPage else {
            view.goBack()
            return
        }
        show(pageURL)
    }

    func goForward() { view.goForward() }

    func openInDefaultBrowser() {
        if let address { NSWorkspace.shared.open(address) }
    }

    // MARK: The web view

    private func makeView() -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = Self.storage
        // Only a click opens a new window; see `createWebViewWith`.
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = self
        view.uiDelegate = self
        func follow<Value>(_ key: KeyPath<WKWebView, Value>) -> NSKeyValueObservation {
            view.observe(key) { [weak self] _, _ in MainActor.assumeIsolated { self?.update() } }
        }
        changes = [
            follow(\.title), follow(\.url), follow(\.isLoading), follow(\.canGoBack),
            follow(\.canGoForward),
        ]
        return view
    }

    private func update() {
        func set<Value: Equatable>(
            _ key: ReferenceWritableKeyPath<BrowserPage, Value>, _ value: Value
        ) {
            if self[keyPath: key] != value { self[keyPath: key] = value }
        }
        set(\.title, view.title ?? "")
        set(\.loading, view.isLoading)
        set(\.hasEarlier, view.canGoBack)
        set(\.canGoForward, view.canGoForward)
        // A page can change its address without loading, also while it is hidden.
        guard !view.isLoading, let url = Self.web(view.url), pageURL != nil else { return }
        if !shown, url != pageURL { show(url) }
        if shown {
            pageURL = url
            set(\.address, url)
        }
    }

    private func show(_ url: URL?) {
        failure = nil
        shown = true
        if let url { (address, pageURL) = (url, url) }
    }

    private func fail(_ reason: String) {
        uncommitted = false
        shown = false
        failure = reason
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        self.navigation = navigation
        uncommitted = true
        failure = nil
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        uncommitted = false
        if asksAnew { (hasAsked, isSilenced, asksAnew) = (false, false, false) }
        show(Self.web(webView.url))
        update()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if navigation === self.navigation { self.navigation = nil }
    }

    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        failed(navigation, error as NSError)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        failed(navigation, error as NSError)
    }

    private func failed(_ navigation: WKNavigation?, _ error: NSError) {
        guard let navigation, navigation === self.navigation else { return }
        self.navigation = nil
        uncommitted = false
        update()
        // Stopped by the user, or by `decidePolicyFor`. The last page stays.
        let stopped =
            error.domain == NSURLErrorDomain
            ? error.code == NSURLErrorCancelled
            : error.domain == "WebKitErrorDomain" && error.code == 102
        guard !stopped else { return }
        if let url = Self.web(error.userInfo[NSURLErrorFailingURLErrorKey] as? URL) {
            address = url
        }
        fail(Self.reason(error, host: address.map(Self.host) ?? "The server"))
    }

    private static func host(_ url: URL) -> String {
        let host = url.host() ?? ""
        return url.port.map { "\(host):\($0)" } ?? host
    }

    static func reason(_ error: NSError, host: String) -> String {
        guard error.domain == NSURLErrorDomain else { return error.localizedDescription }
        switch error.code {
        case NSURLErrorCannotConnectToHost, NSURLErrorTimedOut, NSURLErrorNetworkConnectionLost:
            return "\(host) did not answer. Check that the server is running."
        case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed:
            return "\(host) was not found. Check the address."
        case NSURLErrorNotConnectedToInternet:
            return "This Mac is not connected to the internet."
        case NSURLErrorServerCertificateUntrusted, NSURLErrorServerCertificateHasBadDate,
            NSURLErrorServerCertificateHasUnknownRoot, NSURLErrorServerCertificateNotYetValid:
            return "The certificate of \(host) is not trusted."
        default:
            return error.localizedDescription
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        navigation = nil
        update()
        fail("The page stopped working.")
    }

    /// Pages open here, mail links in the mail app. A page cannot start other apps.
    func webView(
        _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
    ) {
        let scheme = action.request.url?.scheme?.lowercased() ?? ""
        if scheme == "mailto", action.navigationType == .linkActivated, let url = action.request.url
        {
            NSWorkspace.shared.open(url)
        }
        decisionHandler(
            ["http", "https", "about", "blob", "data"].contains(scheme) ? .allow : .cancel)
    }

    func webView(
        _ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationResponsePolicy) -> Void
    ) {
        guard response.isForMainFrame, !response.canShowMIMEType else {
            return decisionHandler(.allow)
        }
        decisionHandler(.cancel)
        uncommitted = false
        // A file that the page made itself: the page stays.
        guard let url = Self.web(response.response.url) else { return }
        navigation = nil
        address = url
        fail("This file cannot be shown here. Open it in the default browser.")
    }

    /// A link for a new window opens in this tab.
    func webView(
        _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
        for action: WKNavigationAction, windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if Self.web(action.request.url) != nil { navigation = webView.load(action.request) }
        return nil
    }
}
