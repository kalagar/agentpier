import AppKit
import UserNotifications

/// Tells the user about a chat they are not looking at, when its turn ends or it
/// waits for an answer: a notification, a Dock bounce and a Dock badge.
@MainActor
final class Attention: NSObject, UNUserNotificationCenterDelegate {
    enum Event: Equatable { case finished, needsYou }

    /// What of a chat was already seen here.
    struct Mark: Equatable {
        var finished = 0
        /// Open cards, and a prompt from the other chat.
        var asks: Set<String> = []

        /// What happened since `old`. A queued message keeps the chat busy, so nothing finished yet.
        func event(since old: Mark, busy: Bool) -> Event? {
            if !asks.subtracting(old.asks).isEmpty { return .needsYou }
            return finished > old.finished && !busy ? .finished : nil
        }
    }

    private let store: SessionStore
    private weak var window: NSWindow?
    private let onOpen: (Session) -> Void
    private var marks: [UUID: Mark] = [:]
    /// Chats that finished and were not looked at since.
    private var unseen: Set<UUID> = []
    /// Nil outside an app bundle, where macOS has no notifications.
    private let center = Bundle.main.bundleURL.pathExtension == "app" ? UNUserNotificationCenter.current() : nil

    init(store: SessionStore, window: NSWindow, onOpen: @escaping (Session) -> Void) {
        self.store = store
        self.window = window
        self.onOpen = onOpen
        super.init()
        center?.delegate = self
        center?.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        // Coming back to the app is not something observation sees.
        for name in [NSApplication.didBecomeActiveNotification, NSWindow.didDeminiaturizeNotification,
                     NSWindow.didBecomeKeyNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(sync), name: name, object: nil)
        }
        sync()
    }

    private func looking(at session: Session) -> Bool {
        NSApp.isActive && window?.isVisible == true && store.shown.contains { $0 === session }
    }

    @objc private func sync() {
        withObservationTracking { update() } onChange: { [weak self] in
            Task { @MainActor in self?.sync() }
        }
    }

    private func update() {
        var next: [UUID: Mark] = [:]
        var waiting = 0
        var seen: [UUID] = []
        for session in store.sessions {
            var asks = Set(session.chat.approvals.map(\.id))
            if let incoming = session.incoming { asks.insert("incoming \(incoming.arrived)") }
            let mark = Mark(finished: session.chat.turn.finished, asks: asks)
            let event = mark.event(since: marks[session.id] ?? Mark(), busy: session.busy)
            next[session.id] = mark
            if looking(at: session) {
                unseen.remove(session.id)
                seen.append(session.id)
                continue
            }
            if event == .finished { unseen.insert(session.id) }
            if !asks.isEmpty || unseen.contains(session.id) { waiting += 1 }
            if let event { announce(event, session) }
        }
        // Closed tabs.
        let gone = marks.keys.filter { next[$0] == nil }
        unseen.formIntersection(next.keys)
        marks = next
        center?.removeDeliveredNotifications(withIdentifiers: (seen + gone).map(\.uuidString))
        NSApp.dockTile.badgeLabel = waiting == 0 ? nil : "\(waiting)"
    }

    private func announce(_ event: Event, _ session: Session) {
        // Until the app comes forward when it waits for an answer, once when it is done.
        NSApp.requestUserAttention(event == .needsYou ? .criticalRequest : .informationalRequest)
        let content = UNMutableNotificationContent()
        content.title = "\(session.agent.label) \(event == .needsYou ? "needs you" : "finished")"
        content.subtitle = session.project.name
        content.body = String(session.title.prefix(100))
        content.sound = .default
        // The same chat replaces its earlier notification.
        center?.add(UNNotificationRequest(identifier: session.id.uuidString, content: content, trigger: nil))
    }

    /// Also while the app is in front, with another chat selected.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .sound, .list])
    }

    /// A click opens the chat.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler done: @escaping () -> Void) {
        let id = UUID(uuidString: response.notification.request.identifier)
        Task { @MainActor in
            if let session = store.sessions.first(where: { $0.id == id }) { onOpen(session) }
        }
        done()
    }
}
