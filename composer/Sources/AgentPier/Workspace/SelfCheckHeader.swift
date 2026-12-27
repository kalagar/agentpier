import AppKit
import SwiftUI

extension SessionHistory {
    /// The tabs lie where a title bar takes clicks. They must still get them, over
    /// their whole height, and the window's buttons are level with them.
    @MainActor
    static func checkWindowHeader() {
        let project = Project(path: "/nonexistent/header", lastOpened: nil, isFavorite: false), store = SessionStore()
        store.open(project)
        let sessions = [Session(terminalIn: project), Session(terminalIn: project)]
        sessions.forEach(store.add)
        let panel = SidePanel(), window = WorkspaceController.makeWindow()
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: WorkspaceView(
            store: store, panel: panel, past: PastConversations(), onAddProject: {}, onRemoveProject: { _ in }, onNewSession: {},
            onNewTerminal: {}, onClose: { _ in }, onNewChat: { _ in }, onOpenPast: { _, _ in }, onSearch: { _ in }, onSettings: {}))
        window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
        window.orderFrontRegardless()
        defer { window.close() }
        func settle(_ time: TimeInterval = 0.05) { RunLoop.main.run(until: .now + time) }
        settle(0.5)

        /// From the window's top left corner.
        func click(_ x: CGFloat, _ y: CGFloat) {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: window.frame.height - y), modifierFlags: [],
                                               timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                               context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
                NSApplication.shared.postEvent(event, atStart: true)
                window.sendEvent(NSApplication.shared.nextEvent(matching: .any, until: .now + 1, inMode: .default, dequeue: true)!)
            }
            settle()
        }
        // The first and the second half of the strip, right of the widest sidebar.
        for y in [6, 20, 34] as [CGFloat] {
            click(500, y)
            precondition(store.selected?.id == sessions[0].id, "first tab at \(y)")
            click(1000, y)
            precondition(store.selected?.id == sessions[1].id, "second tab at \(y)")
        }
        // The button at the right edge opens the side panel.
        click(1176, 20)
        precondition(panel.shown)

        let close = window.standardWindowButton(.closeButton)!
        let middle = window.frame.height - close.convert(close.bounds, to: nil).midY
        precondition(abs(middle - WindowHeader.height / 2) <= 1, "window buttons at \(middle)")
    }
}
