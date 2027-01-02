import AppKit
import SwiftUI

extension SessionHistory {
    /// The widths of the sidebar and the side panel, and the panel that covers the chat.
    @MainActor
    static func checkPanelLayout() {
        let project = Project(path: "/nonexistent/layout", lastOpened: nil, isFavorite: false), store = SessionStore()
        store.open(project)
        let controller = WorkspaceController(store: store)
        let chats = (0..<2).map { _ in
            controller.session(for: SavedTab(id: UUID(), project: project.path, agent: .fallback), in: project, text: "")
        }
        chats.forEach(store.add)
        let tab = SideTab(in: Project(path: NSTemporaryDirectory(), lastOpened: nil, isFavorite: false))
        chats[1].add(tab)
        defer { tab.stop() }
        let terminal = tab.shell!.view

        let panel = SidePanel(width: 500), window = WorkspaceController.makeWindow()
        window.isReleasedWhenClosed = false
        store.onSelect = { panel.maximized = false }
        store.onLeave = { window.makeFirstResponder(nil) }
        window.contentView = NSHostingView(rootView: WorkspaceView(
            store: store, panel: panel, past: PastConversations(), auth: AuthModel(), onAddProject: {}, onRemoveProject: { _ in }, onNewSession: {},
            onNewSideTab: { _ in }, onClose: { _ in }, onCloseSide: { _, _ in }, onNewChat: { _ in }, onOpenPast: { _, _ in }, onSearch: { _ in }, onSettings: {}))
        window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
        window.setContentSize(NSSize(width: 1800, height: 780))
        window.orderFrontRegardless()
        defer { window.close() }
        /// Until nothing has moved for a moment: the panel slides in and out.
        func settle() {
            var last = NSRect.null, still = 0
            let end = Date().addingTimeInterval(10)
            while still < 8, Date() < end {
                RunLoop.main.run(until: .now + 0.05)
                let place = terminal.convert(terminal.bounds, to: nil)
                still = place == last ? still + 1 : 0
                last = place
            }
        }
        settle() // Opened later, the panel may have its width already.
        panel.shown = true
        settle()

        func splits(in view: NSView) -> [NSSplitView] { ((view as? NSSplitView).map { [$0] } ?? []) + view.subviews.flatMap(splits) }
        /// The sidebar with the rest, then the chat with the side panel.
        func drag(_ split: Int, to x: CGFloat) {
            splits(in: window.contentView!)[split].setPosition(x, ofDividerAt: 0)
            settle()
        }
        /// The terminal has 4 points of room on each side.
        func panelEdges() -> [CGFloat] {
            let place = terminal.convert(terminal.bounds, to: nil)
            return [place.minX - 4, place.maxX + 4].map { $0.rounded() }
        }
        func near(_ edges: [CGFloat], _ left: CGFloat, _ right: CGFloat) -> Bool { abs(edges[0] - left) <= 2 && abs(edges[1] - right) <= 2 }
        func click(fromRight distance: CGFloat) {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = NSEvent.mouseEvent(with: type, location: NSPoint(x: window.frame.width - distance, y: window.frame.height - WindowHeader.height / 2),
                                               modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                               context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
                NSApplication.shared.postEvent(event, atStart: true)
                window.sendEvent(NSApplication.shared.nextEvent(matching: .any, until: .now + 1, inMode: .default, dequeue: true)!)
            }
            settle()
        }

        // As wide as when the app quit.
        precondition(near(panelEdges(), 1300, 1800) && abs(panel.latestWidth! - 500) <= 2, "saved width \(panelEdges())")

        // The panel takes all but the chat's 360 points.
        let sidebar = splits(in: window.contentView!)[0].arrangedSubviews[0].frame.width
        drag(1, to: 10)
        precondition(near(panelEdges(), sidebar + 361, 1800), "widest panel \(panelEdges())")
        drag(1, to: 700)
        let before = panelEdges()
        // Other updates of the window leave the width as it was dragged.
        for _ in 0..<3 {
            store.folderChecks += 1
            Zoom.shared.zoomIn()
            settle()
            Zoom.shared.reset()
            settle()
        }
        precondition(near(panelEdges(), before[0], before[1]), "after updates \(panelEdges()), before \(before)")

        // The button beside the one that hides the panel. The terminal keeps the keyboard.
        click(fromRight: 48)
        precondition(panel.maximized && near(panelEdges(), sidebar, 1800), "maximized \(panelEdges())")
        precondition(window.firstResponder === terminal && panel.keyboardTab(of: chats[1]) === tab)
        click(fromRight: 48)
        precondition(!panel.maximized && near(panelEdges(), before[0], before[1]), "restored \(panelEdges()), before \(before)")
        precondition(window.firstResponder === terminal)

        // Choosing a chat brings the chat back, also the one that was in front.
        click(fromRight: 48)
        store.select(chats[1])
        settle()
        precondition(panel.shown && !panel.maximized && near(panelEdges(), before[0], before[1]), "chosen again \(panelEdges())")
        click(fromRight: 48)
        store.select(chats[0])
        settle()
        precondition(!panel.maximized && window.firstResponder is NSTextView && window.firstResponder !== terminal)
        store.select(chats[1])
        settle()

        // A hidden panel comes back beside the chat.
        panel.toggleMaximized(beside: chats[1])
        panel.toggle(beside: chats[1])
        precondition(!panel.shown && !panel.maximized && abs(panel.latestWidth! - (before[1] - before[0])) <= 2)
        panel.toggle(beside: chats[1])
        settle()
        precondition(near(panelEdges(), before[0], before[1]), "hidden while maximized, then shown \(panelEdges())")
        panel.toggle(beside: chats[1])
        settle()
        panel.toggle(beside: chats[1])
        settle()
        precondition(near(panelEdges(), before[0], before[1]), "hidden, then shown \(panelEdges())")

        // A window that got smaller meanwhile has less room for it.
        click(fromRight: 48)
        window.setContentSize(NSSize(width: 1000, height: 780))
        settle()
        click(fromRight: 48)
        precondition(!panel.maximized && panelEdges()[1] <= 1001 && panelEdges()[0] >= 200 + 360, "restored in a small window \(panelEdges())")
        window.setContentSize(NSSize(width: 1800, height: 780))
        settle()

        // A wide sidebar leaves both their smallest width, and gives way in a small window.
        drag(0, to: 1700)
        precondition(near(panelEdges(), 1520, 1800), "widest sidebar \(panelEdges())")
        window.setContentSize(NSSize(width: 900, height: 780))
        settle()
        precondition(near(panelEdges(), 620, 900), "smallest window \(panelEdges())")
    }
}
