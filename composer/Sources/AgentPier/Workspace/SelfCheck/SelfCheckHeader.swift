import AppKit
import SwiftUI

extension SessionHistory {
    /// The tabs lie where a title bar takes clicks. They must still get them, over
    /// their whole height, and the window's buttons are level with them.
    @MainActor
    static func checkWindowHeader() {
        let project = Project(path: "/nonexistent/header", lastOpened: nil, isFavorite: false), store = SessionStore()
        store.open(project)
        // New chats: their page has a background that reaches under the title bar.
        let controller = WorkspaceController(store: store)
        let sessions = (0..<2).map { _ in
            controller.session(for: SavedTab(id: UUID(), project: project.path, agent: .fallback), in: project, text: "")
        }
        sessions.forEach(store.add)
        let panel = SidePanel(), window = WorkspaceController.makeWindow()
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: WorkspaceView(
            store: store, panel: panel, past: PastConversations(), onAddProject: {}, onRemoveProject: { _ in }, onNewSession: {},
            onNewSideTab: { _ in }, onClose: { _ in }, onCloseSide: { _, _ in }, onNewChat: { _ in }, onOpenPast: { _, _ in }, onSearch: { _ in }, onSettings: {}))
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

        /// Also after the system laid out the title bar again.
        func checkButtons() {
            for width in [1201, 1200] as [CGFloat] {
                window.setContentSize(NSSize(width: width, height: 780))
                settle()
                for type in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                    let button = window.standardWindowButton(type)!
                    let middle = window.frame.height - button.convert(button.bounds, to: nil).midY
                    precondition(abs(middle - WindowHeader.height / 2) <= 1, "window buttons at \(middle), \(Zoom.shared.percent)%")
                    let inFrame = window.contentView!.superview!
                    precondition(inFrame.hitTest(inFrame.convert(button.bounds, from: button).center)?.isDescendant(of: button) == true, "button covered")
                }
            }
        }
        checkButtons()
        while Zoom.shared.canZoomIn {
            Zoom.shared.zoomIn()
            settle(0.2)
            guard Zoom.shared.percent % 50 == 0 else { continue }
            checkButtons()
            // The whole height of a tab still takes clicks. The panel is open, so the tabs end at 780.
            for y in [0.15, 0.5, 0.85].map({ $0 * WindowHeader.height }) {
                click(420, y)
                precondition(store.selected?.id == sessions[0].id, "first tab at \(y), \(Zoom.shared.percent)%")
                click(700, y)
                precondition(store.selected?.id == sessions[1].id, "second tab at \(y), \(Zoom.shared.percent)%")
            }
        }
        while Zoom.shared.canZoomOut { Zoom.shared.zoomOut() }
        settle(0.2)
        checkButtons()
        Zoom.shared.reset()
        panel.shown = false
        settle(0.5)

        func editors(in view: NSView) -> [PromptTextView] {
            ((view as? PromptTextView).map { [$0] } ?? []) + view.subviews.flatMap(editors)
        }
        store.select(sessions[0])
        settle()
        store.select(sessions[1])
        settle()
        let prompts = editors(in: window.contentView!)
        precondition(prompts.count == 2, "Both tab editors must stay mounted")
        let widths = prompts.map { $0.frame.width }
        window.setContentSize(NSSize(width: 800, height: 660))
        settle()
        let resized = prompts.indices.filter { prompts[$0].frame.width != widths[$0] }
        precondition(resized.count == 1, "Only the visible tab editor should resize")
        let hidden = 1 - resized[0]
        store.select(sessions[0])
        settle(0.2)
        precondition(prompts[hidden].frame.width != widths[hidden], "A tab must resize when it becomes visible")
    }
}

private extension NSRect {
    var center: NSPoint { NSPoint(x: midX, y: midY) }
}
