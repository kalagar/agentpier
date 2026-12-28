import SwiftUI
import WebKit

/// A browser tab: Figma's "Browser Bar" and the page, or why there is none.
struct BrowserView: View {
    let tab: SideTab
    let page: BrowserPage
    let panel: SidePanel

    private enum Part { case address, content }
    @FocusState private var focus: Part?
    @State private var text = ""

    var body: some View {
        VStack(spacing: 0) {
            bar
            content
        }
        .onAppear {
            page.appear()
            text = page.text
        }
        .onChange(of: page.text) { if focus != .address { text = page.text } }
        // So that ⌘W means this tab. The page itself reports its keyboard to AppKit.
        .onChange(of: focus) {
            if focus != nil { panel.focusedContent = tab.id } else if panel.focusedContent == tab.id { panel.focusedContent = nil }
            if focus != .address { text = page.text }
        }
        // A step later: the address cannot take it while the panel is still opening.
        .onChange(of: panel.focusRequests, initial: true) {
            if panel.takesFocus(tab) { DispatchQueue.main.async { takeKeyboard() } }
        }
        .onChange(of: page.failure) {
            // The page that had the keyboard is hidden.
            if page.failure != nil, page.opened, page.view.hasKeyboard { focus = .content }
        }
        .onChange(of: page.shown) { if page.shown, focus == .content { focusPage() } }
        .onDisappear { if panel.focusedContent == tab.id { panel.focusedContent = nil } }
    }

    private var bar: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control)
        return HStack(spacing: 2.zoomed) {
            button("Back", "arrow.left", enabled: page.canGoBack, action: page.goBack)
            button("Forward", "arrow.right", enabled: page.canGoForward, action: page.goForward)
            if page.loading {
                button("Stop", "xmark", enabled: true, action: page.stop)
            } else {
                button("Reload", "arrow.clockwise", enabled: page.address != nil, action: page.reload)
            }
            TextField("Address", text: $text, prompt: Text("Enter an address").foregroundStyle(Theme.Palette.textPlaceholder))
                .textFieldStyle(.plain)
                .font(Theme.Typeface.secondary)
                .foregroundStyle(Theme.Palette.textPrimary)
                .tint(Theme.Palette.focus)
                .focused($focus, equals: .address)
                .onSubmit(enter)
                .padding(.horizontal, 10.zoomed)
                .frame(height: 28.zoomed)
                .background(Theme.Palette.sidebarBackground, in: shape)
                .overlay(shape.strokeBorder(focus == .address ? Theme.Palette.focus : Theme.Palette.border))
                .accessibilityLabel("Address")
            button("Open in Default Browser", "arrow.up.right.square", enabled: page.address != nil, action: page.openInDefaultBrowser)
        }
        .padding(.horizontal, Theme.Space.xs)
        .frame(height: 42.zoomed)
        .overlay(alignment: .bottom) { Hairline(.horizontal) }
    }

    private func button(_ title: String, _ icon: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(title, systemImage: icon, action: action)
            .labelStyle(.iconOnly)
            .buttonStyle(IconButtonStyle(tint: Theme.Palette.textSecondary))
            .disabled(!enabled)
            .opacity(enabled ? 1 : 0.4)
            .help(title)
    }

    private var content: some View {
        ZStack {
            // Hidden rather than removed, so it keeps the keyboard while it loads.
            if page.opened {
                WebHost(view: page.view, zoom: Zoom.shared.scale)
                    .opacity(page.shown ? 1 : 0)
                    .accessibilityHidden(!page.shown)
            }
            if let failure = page.failure {
                PanelMessage(
                    icon: SideTab.Kind.browser.icon, title: "Cannot open this page", text: failure,
                    action: page.address == nil ? nil : "Try Again", onAction: page.reload
                )
                .contentShape(Rectangle())
                .simultaneousGesture(TapGesture().onEnded { focus = .content })
            } else if page.loading, !page.shown {
                HStack(spacing: 6.zoomed) {
                    ProgressView().controlSize(.small).zoomedControl()
                    Text("Loading").font(Theme.Typeface.caption).foregroundStyle(Theme.Palette.textSecondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .focusable()
        .focusEffectDisabled()
        .focused($focus, equals: .content)
    }

    private func enter() {
        guard !text.allSatisfy(\.isWhitespace) else { return }
        page.enter(text)
        if page.failure == nil { focusPage() } else { focus = .content }
    }

    private func takeKeyboard() {
        if page.text.isEmpty { focus = .address } else if page.failure != nil { focus = .content } else { focusPage() }
    }

    /// Once the page is in the window.
    private func focusPage() {
        DispatchQueue.main.async { page.view.window?.makeFirstResponder(page.view) }
    }
}

/// Places the page's own view.
private struct WebHost: NSViewRepresentable {
    let view: WKWebView
    let zoom: CGFloat

    func makeNSView(context: Context) -> WKWebView { view }
    func updateNSView(_ view: WKWebView, context: Context) { if view.pageZoom != zoom { view.pageZoom = zoom } }
}

extension NSView {
    /// The view, or one inside it, has the keyboard.
    var hasKeyboard: Bool { (window?.firstResponder as? NSView)?.isDescendant(of: self) ?? false }
}
