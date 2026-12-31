import AppKit
import SwiftUI

/// The tabs' pages, each in a hosting view of its own. Only those in view are
/// in the window: AppKit walks every view in it on each step of a resize. The
/// others are kept, so their drafts, scroll positions and undo stay.
struct TabDeck<Page: View>: NSViewRepresentable {
    /// Of all open tabs.
    let ids: [UUID]
    /// One, or two side by side from the left. Empty where no tab is in view.
    let shown: [UUID]
    /// The one of them that has the keyboard.
    let focused: UUID?
    /// A click in the other one.
    let onFocus: (UUID) -> Void
    @ViewBuilder let page: (UUID) -> Page

    func makeNSView(context: Context) -> TabDeckView<Page> { TabDeckView() }

    func updateNSView(_ deck: TabDeckView<Page>, context: Context) {
        deck.onFocus = onFocus
        deck.show(shown, focused: focused, of: ids, enabled: context.environment.isEnabled, page: page)
    }

    /// All the room there is, whatever the page would like.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: TabDeckView<Page>, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions()
    }
}

final class TabDeckView<Page: View>: NSView {
    private var hosts: [UUID: NSHostingView<TabPage<Page>>] = [:]
    private var shown: [UUID] = []
    private var focused: UUID?
    private var monitor: Any?
    var onFocus: (UUID) -> Void = { _ in }

    func show(_ wanted: [UUID], focused: UUID?, of ids: [UUID], enabled: Bool, page: (UUID) -> Page) {
        for id in Set(hosts.keys).subtracting(ids) { hosts.removeValue(forKey: id)?.removeFromSuperview() }
        for old in shown where !wanted.contains(old) {
            guard let host = hosts[old] else { continue }
            // It learns that it is hidden while it is still in the window.
            host.rootView = TabPage(content: page(old), enabled: false, focused: false)
            host.layoutSubtreeIfNeeded()
            host.removeFromSuperview()
        }
        shown = wanted
        self.focused = focused
        for id in wanted {
            let root = TabPage(content: page(id), enabled: enabled, focused: id == focused)
            let host = hosts[id] ?? {
                let host = NSHostingView(rootView: root)
                // The window's limits and its title bar are not the page's business.
                host.sizingOptions = []
                host.safeAreaRegions = []
                hosts[id] = host
                return host
            }()
            if host.superview !== self { addSubview(host) }
            place()
            host.rootView = root
        }
    }

    private func place() {
        let width = (bounds.width / CGFloat(max(shown.count, 1))).rounded()
        for (index, id) in shown.enumerated() {
            let x = CGFloat(index) * width
            hosts[id]?.frame = NSRect(x: x, y: 0, width: index == shown.count - 1 ? bounds.width - x : width, height: bounds.height)
        }
    }

    override func resizeSubviews(withOldSize oldSize: NSSize) { place() }

    /// Before the click arrives, so that what it hits then gets the keyboard.
    override func viewDidMoveToWindow() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = window == nil ? nil : NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self, event.window === self.window else { return }
                for id in self.shown where id != self.focused {
                    if let host = self.hosts[id], host.bounds.contains(host.convert(event.locationInWindow, from: nil)) {
                        self.onFocus(id)
                    }
                }
            }
            return event
        }
    }
}

/// A hosting view starts with a fresh environment.
struct TabPage<Content: View>: View {
    let content: Content
    let enabled: Bool
    let focused: Bool

    var body: some View {
        content.zoomedDefaults().disabled(!enabled).environment(\.paneFocused, focused)
    }
}
