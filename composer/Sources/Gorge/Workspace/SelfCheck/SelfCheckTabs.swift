import AppKit
import SwiftUI

extension SessionHistory {
    /// Two chats side by side, and the marking of what one sends the other.
    @MainActor
    static func checkPairs() {
        let marked = PeerMessage(.reply, from: "Codex · right chat", body: "One\n\n[two]")
        precondition(PeerMessage(marked.text) == marked)
        precondition(PeerMessage("[Reply from me]\n\nx") == nil && PeerMessage("hello") == nil)

        let project = Project(path: "/nonexistent/pairs", lastOpened: nil, isFavorite: false), agent = AgentID.fallback
        let store = SessionStore()
        store.open(project)
        let tabs = ["a", "b", "c"].map { name in
            Session(id: UUID(), agent: agent, project: project, preference: LaunchPreference(),
                    chat: DeferredChat(restoring: name, agent: agent, project: project) { _ in Fake() })
        }
        tabs.forEach(store.add)
        store.pair(tabs[0], tabs[2])
        // The right one moves beside the left one and gets the keyboard.
        precondition(store.tabs(of: project).map(\.id) == [tabs[0], tabs[2], tabs[1]].map(\.id))
        precondition(store.shown.map(\.id) == [tabs[0].id, tabs[2].id] && store.selected === tabs[2])
        precondition(store.partner(of: tabs[0]) === tabs[2] && store.isRight(tabs[2]) && !store.isRight(tabs[0]))
        // Another tab shows alone, and the pair stays.
        store.select(tabs[1])
        precondition(store.shown.map(\.id) == [tabs[1].id] && store.partner(of: tabs[2]) === tabs[0])
        // Closing one half leaves the other in front.
        store.select(tabs[0])
        store.close(tabs[0])
        precondition(store.selected === tabs[2] && store.pairs.isEmpty)
        // A saved pair with a tab that is gone is dropped.
        store.restore(pairs: [[tabs[2].id, UUID()], [tabs[2].id, tabs[1].id]])
        precondition(store.pairs == [[tabs[2].id, tabs[1].id]])
    }

    /// The tab strip: its widths, what VoiceOver reads, and clicks as the window gets them.
    @MainActor
    static func checkTabStrip() {
        // One tab fills the strip, more share it, then they stay at 140 points.
        precondition([1, 2, 3].map { TabRow.tabWidth(strip: 1000, count: $0) } == [1000, 498, (1000 - 8) / 3])
        precondition([4, 5, 40].map { TabRow.tabWidth(strip: 572, count: $0) } == [140, 140, 140])
        precondition(TabRow.tabWidth(strip: 100, count: 2) == 100)
        checkPairs()

        let project = Project(path: "/nonexistent/tabs", lastOpened: nil, isFavorite: false), agent = AgentID.fallback
        func chat(_ title: String) -> (Session, Fake) {
            let fake = Fake()
            let chat = DeferredChat(restoring: "c1", agent: agent, project: project) { _ in fake }
            chat.restored(Loaded(name: title))
            return (Session(id: UUID(), agent: agent, project: project, preference: LaunchPreference(), chat: chat), fake)
        }
        let store = SessionStore()
        store.open(project)
        let sessions = [chat("one").0, chat("two").0, chat("three").0, chat("four").0]
        sessions.forEach(store.add)
        precondition(TabBox.spokenLabel(sessions[0], .idle) == "one, Idle, \(agent.label)")

        var closed: [UUID] = []
        var opened = 0
        let host = NSHostingView(rootView: TabRow(store: store, project: project, onNewSession: { opened += 1 },
                                                  onClose: { closed.append($0.id) }))
        // Four tabs of 140 points, and room for the "+".
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 46), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
        window.orderFrontRegardless()
        defer { window.close() }
        func settle() {
            for _ in 0..<4 {
                RunLoop.main.run(until: .now + 0.02)
                host.layoutSubtreeIfNeeded()
                host.displayIfNeeded()
            }
        }
        /// Through the app's queue, because the tabs look at its current event.
        func click(_ x: CGFloat, button: Int64, up: CGFloat? = nil) {
            let left = button == 0
            for (type, x) in [(left ? NSEvent.EventType.leftMouseDown : .otherMouseDown, x), (left ? .leftMouseUp : .otherMouseUp, up ?? x)] {
                var event = NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: 23), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                               windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
                if !left {
                    let raw = event.cgEvent!
                    raw.setIntegerValueField(.mouseEventButtonNumber, value: button)
                    event = NSEvent(cgEvent: raw)!
                }
                NSApplication.shared.postEvent(event, atStart: true)
                let next = NSApplication.shared.nextEvent(matching: .any, until: .now + 1, inMode: .default, dequeue: true)!
                window.sendEvent(next)
            }
            settle()
        }
        settle()
        let ids = sessions.map(\.id)
        // In the background, on the selected tab and on a close button.
        for (x, id) in [(60, ids[0]), (204, ids[1]), (492, ids[3]), (134, ids[0])] as [(CGFloat, UUID)] {
            click(x, button: 2)
            precondition(closed == [id] && store.selected!.id == ids[3])
            closed = []
        }
        // Let go elsewhere, on the empty part, beside "+", and another button.
        click(60, button: 2, up: 204)
        click(5, button: 2)
        click(630, button: 2)
        click(60, button: 3)
        precondition(closed.isEmpty && store.selected!.id == ids[3])
        // One click on "+" opens a tab, without a menu.
        precondition(opened == 0)
        click(620, button: 0)
        precondition(opened == 1)
        // The other clicks still reach the tab and its close button.
        click(60, button: 0)
        precondition(closed.isEmpty && store.selected!.id == ids[0])
        for x in [278, 293] as [CGFloat] {
            click(x, button: 0)
            precondition(closed == [ids[1]] && store.selected!.id == ids[0])
            closed = []
        }
    }
}
