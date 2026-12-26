import AppKit
import SwiftUI

/// Standalone desktop mode: a workspace window (session sidebar + embedded
/// terminals). ⌘N opens the existing AgentPier window to add a session.
@MainActor
final class WorkspaceController: NSObject, NSWindowDelegate {
    private let store = SessionStore()
    private let panel = SidePanel()
    private var window: NSWindow?
    private var settingsWindow: NSWindow?

    func start() {
        NSApp.setActivationPolicy(.regular)
        NSApp.mainMenu = makeMenu()

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 780),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = "AgentPier"
        window.contentView = NSHostingView(rootView: WorkspaceView(
            store: store, panel: panel,
            onNew: { [weak self] in self?.newSession() },
            onClose: { [weak self] in self?.close($0) }))
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("Workspace")
        window.center()
        window.makeKeyAndOrderFront(nil)
        self.window = window
        restore()
        store.keepSaved()
        NSApp.activate()
    }

    var hasWork: Bool { store.sessions.contains(where: \.hasWork) }

    func stopAll() {
        store.save()
        store.sessions.forEach { $0.chat?.stop() }
    }

    func showIfClosed() {
        guard let window, !window.isVisible, !window.isMiniaturized else { return }
        window.makeKeyAndOrderFront(nil)
    }

    /// True when nothing would be lost, or the user agrees to lose it.
    func confirmQuit() -> Bool {
        let busy = store.sessions.filter(\.busy).count
        let drafts = store.sessions.filter(\.hasDraft).count
        guard busy + drafts > 0 else { return true }
        var lost: [String] = []
        if busy > 0 { lost.append(busy == 1 ? "1 agent is still working and will stop." : "\(busy) agents are still working and will stop.") }
        if drafts > 0 { lost.append(drafts == 1 ? "1 unsent draft will be lost." : "\(drafts) unsent drafts will be lost.") }
        return Self.confirm("Quit AgentPier?", lost.joined(separator: " "), action: "Quit")
    }

    private func close(_ session: Session) {
        if session.busy || session.hasDraft {
            let lost = session.busy ? "\(session.agent.label) is still working and will stop." : "Your unsent draft will be lost."
            guard Self.confirm("Close this session?", lost, action: "Close Session") else { return }
        }
        store.close(session)
    }

    private static func confirm(_ title: String, _ detail: String, action: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        alert.addButton(withTitle: action).hasDestructiveAction = true
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    /// ⌘N / +: open a session showing the composer ("What are we building
    /// today?"). The agent starts with the first message, which turns the view
    /// into the chat.
    @objc func newSession() {
        let setup = ComposerModel(agent: nil)
        setup.onBrowse = { [weak self, weak setup] in if let setup { self?.browse(setup) } }
        let chat = DeferredChat { [weak setup] prompt in
            guard let setup, let project = setup.project else { throw SetupError(message: "Select a project folder") }
            if let issue = setup.blockingIssue { throw SetupError(message: issue) }
            return Self.startChat(setup.agent, project, LaunchPreference(model: setup.model, effort: setup.effort), prompt)
        }
        setup.onLaunch = { [weak chat] request in
            guard !request.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw SetupError(message: "Write a first message")
            }
            try chat?.start(request.prompt)
        }
        let session = Session(setup: setup, chat: chat)
        // Esc closes a session that never started, unless it holds a draft.
        setup.onFinished = { [weak self, weak session] launched in
            if !launched, let session, !session.hasDraft { self?.store.close(session) }
        }
        store.add(session)
        showIfClosed()
    }

    private static func startChat(_ agent: AgentID, _ project: Project, _ preference: LaunchPreference,
                                  _ prompt: String, resuming id: String? = nil) -> any AgentChat {
        let arguments = Providers.provider(for: agent.provider)
            .launchArguments(model: preference.model, effort: preference.effort)
        return agent.provider == .claude
            ? ClaudeChat(agent: agent, directory: project.path, arguments: arguments, prompt: prompt, resuming: id)
            : CodexChat(agent: agent, directory: project.path, arguments: arguments, prompt: prompt, resuming: id)
    }

    /// Reopens the sessions of the last run. Conversations load in the
    /// background; no agent starts until the user sends a message.
    private func restore() {
        let saved = SavedSessions.load()
        for entry in saved.sessions {
            // An account that was removed must not fall back to another one.
            guard let agent = AgentID.configured(entry.agent) else { continue }
            let project = Project(path: entry.project, lastOpened: nil, isFavorite: false)
            let preference = LaunchPreference(model: entry.model, effort: entry.effort)
            let chat = DeferredChat(restoring: entry.id) { prompt in
                Self.startChat(agent, project, preference, prompt, resuming: entry.id)
            }
            let session = Session(agent: agent, project: project, preference: preference, chat: chat)
            store.add(session)
            Task { chat.restored(await SessionHistory.load(id: entry.id, agent: agent), project: project) }
        }
        if let selected = store.sessions.first(where: { $0.saved?.id == saved.selected }) { store.selection = selected.id }
    }

    private struct SetupError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    @objc func toggleSidePanel() { panel.shown.toggle() }

    @objc func showSettings() {
        if let settingsWindow { settingsWindow.makeKeyAndOrderFront(nil); return }
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 360),
                         styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        w.title = "Settings"
        w.isReleasedWhenClosed = false
        w.contentView = NSHostingView(rootView: SettingsView { [weak self] agent in self?.signIn(agent) })
        w.delegate = self
        w.center()
        w.makeKeyAndOrderFront(nil)
        settingsWindow = w
    }

    private func signIn(_ agent: AgentID) {
        guard let script = try? SessionLauncher.stageLogin(agent) else { return }
        let home = Project(path: FileManager.default.homeDirectoryForCurrentUser.path, lastOpened: nil, isFavorite: false)
        store.add(Session(agent: agent, project: home, scriptPath: script.path))
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === settingsWindow { settingsWindow = nil }
    }

    private func browse(_ model: ComposerModel) {
        guard let window else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Select"
        panel.message = "Choose a project folder"
        panel.beginSheetModal(for: window) { response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in
                model.selectFolder(url)
                model.promptFocusToken += 1
            }
        }
    }

    private func makeMenu() -> NSMenu {
        let main = NSMenu()
        func add(_ title: String, _ items: [NSMenuItem]) {
            let item = NSMenuItem()
            let menu = NSMenu(title: title)
            items.forEach(menu.addItem)
            item.submenu = menu
            main.addItem(item)
        }
        let new = NSMenuItem(title: "New Session", action: #selector(newSession), keyEquivalent: "n")
        new.target = self
        let prefs = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        prefs.target = self
        let terminal = NSMenuItem(title: "Toggle Terminal Panel", action: #selector(toggleSidePanel), keyEquivalent: "j")
        terminal.target = self
        add("AgentPier", [prefs, NSMenuItem(title: "Quit AgentPier", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")])
        add("Session", [new])
        add("Edit", [
            NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"),
            NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "Z"),
            .separator(),
            NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"),
            NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"),
            NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"),
            NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"),
        ])
        add("View", [terminal])
        add("Window", [NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")])
        return main
    }
}
