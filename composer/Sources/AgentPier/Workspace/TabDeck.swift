import AppKit
import SwiftUI

/// The tabs' pages, each in a hosting view of its own. Only the selected one is
/// in the window: AppKit walks every view in it on each step of a resize. The
/// others are kept, so their drafts, scroll positions and undo stay.
struct TabDeck<Page: View>: NSViewRepresentable {
    /// Of all open tabs.
    let ids: [UUID]
    /// Nil where no tab is in view.
    let selected: UUID?
    @ViewBuilder let page: (UUID) -> Page

    func makeNSView(context: Context) -> TabDeckView<Page> { TabDeckView() }

    func updateNSView(_ deck: TabDeckView<Page>, context: Context) {
        deck.show(selected, of: ids, enabled: context.environment.isEnabled, page: page)
    }

    /// All the room there is, whatever the page would like.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: TabDeckView<Page>, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions()
    }
}

final class TabDeckView<Page: View>: NSView {
    private var hosts: [UUID: NSHostingView<TabPage<Page>>] = [:]
    private var shown: UUID?

    func show(_ selected: UUID?, of ids: [UUID], enabled: Bool, page: (UUID) -> Page) {
        for id in Set(hosts.keys).subtracting(ids) { hosts.removeValue(forKey: id)?.removeFromSuperview() }
        if let old = shown, old != selected, let host = hosts[old] {
            // It learns that it is hidden while it is still in the window.
            host.rootView = TabPage(content: page(old), enabled: false)
            host.layoutSubtreeIfNeeded()
            host.removeFromSuperview()
        }
        shown = selected
        guard let selected else { return }
        let root = TabPage(content: page(selected), enabled: enabled)
        let host = hosts[selected] ?? {
            let host = NSHostingView(rootView: root)
            // The window's limits and its title bar are not the page's business.
            host.sizingOptions = []
            host.safeAreaRegions = []
            host.autoresizingMask = [.width, .height]
            hosts[selected] = host
            return host
        }()
        if host.superview !== self {
            host.frame = bounds
            addSubview(host)
        }
        host.rootView = root
    }
}

/// A hosting view starts with a fresh environment.
struct TabPage<Content: View>: View {
    let content: Content
    let enabled: Bool

    var body: some View {
        content.zoomedDefaults().disabled(!enabled)
    }
}
