import AppKit
import SwiftUI

/// Standalone desktop mode: a workspace window with projects in the sidebar and
/// a row of session and terminal tabs per project.
@MainActor
final class WorkspaceController: NSObject, NSWindowDelegate, NSMenuItemValidation {
    private let store = SessionStore()
    private let panel = SidePanel()
    private var window: NSWindow?
    private var settingsWindow: NSWindow?
    private var signIns: [AgentID: (window: NSWindow, terminal: TerminalProcess)] = [:]

    func start() {
        NSApp.setActivationPolicy(.regular)
        NSApp.mainMenu = makeMenu()

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 780),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = "AgentPier"
        window.contentView = NSHostingView(rootView: WorkspaceView(
            store: store, panel: panel,
            onAddProject: { [weak self] in self?.addProject() },
            onRemoveProject: { [weak self] in self?.remove($0) },
            onNewSession: { [weak self] in self?.newSession() },
            onNewTerminal: { [weak self] in self?.newTerminal() },
            onClose: { [weak self] in self?.close($0) }))
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("Workspace")
        window.center()
        window.makeKeyAndOrderFront(nil)
        self.window = window
        store.onLeave = { [weak window] in window?.makeFirstResponder(nil) }
        restore()
        store.keepSaved()
        NSApp.activate()
    }

    var hasWork: Bool { store.sessions.contains(where: \.hasWork) }

    func stopAll() {
        store.save()
        store.sessions.forEach { $0.stop() }
        panel.stopAll()
        signIns.values.forEach { $0.terminal.stop() }
    }

    func showIfClosed() {
        guard let window, !window.isVisible, !window.isMiniaturized else { return }
        window.makeKeyAndOrderFront(nil)
    }

    /// True when nothing would be lost, or the user agrees to lose it.
    func confirmQuit() -> Bool {
        let lost = Self.lostWork(store.sessions)
        return lost.isEmpty || Self.confirm("Quit AgentPier?", lost.joined(separator: " "), action: "Quit")
    }

    private static func lostWork(_ sessions: [Session]) -> [String] {
        let busy = sessions.filter(\.busy).count
        let drafts = sessions.filter(\.hasDraft).count
        var lost: [String] = []
        if busy > 0 { lost.append(busy == 1 ? "1 agent is still working and will stop." : "\(busy) agents are still working and will stop.") }
        if drafts > 0 { lost.append(drafts == 1 ? "1 unsent draft will be lost." : "\(drafts) unsent drafts will be lost.") }
        return lost
    }

    // MARK: Projects

    /// ⌘O: choose a folder; one that is already listed is only selected.
    @objc func addProject() {
        guard let window, window.attachedSheet == nil else { return }
        window.makeKeyAndOrderFront(nil)
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Add"
        panel.message = "Choose a project folder"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in
                self?.store.open(Project(path: Project.normalizedPath(url), lastOpened: nil, isFavorite: false))
            }
        }
    }

    @objc func removeSelectedProject() {
        if let project = store.selectedProject { remove(project) }
    }

    private func remove(_ project: Project) {
        let detail = Self.lostWork(store.tabs(of: project))
            + ["Its tabs will close. The folder and its conversations stay on disk."]
        guard Self.confirm("Remove \(project.name)?", detail.joined(separator: " "), action: "Remove Project") else { return }
        store.remove(project)
        panel.closeShell(in: project)
    }

    // MARK: Tabs

    /// ⌘W: closes the tab in front, or the window when it is not the workspace.
    @objc func closeTab() {
        guard let key = NSApp.keyWindow, key !== window else {
            if window?.isKeyWindow == true, let tab = store.selected { close(tab) }
            return
        }
        key.performClose(nil)
    }

    /// ⌘T
    @objc func newTerminal() {
        guard let project = store.selectedProject else { return }
        store.folderChecks += 1
        store.add(Session(terminalIn: project))
        window?.makeKeyAndOrderFront(nil)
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

    /// ⌘N: open a tab showing the composer ("What are we building today?").
    /// The agent starts with the first message, which turns the view into the
    /// chat.
    @objc func newSession() {
        guard let project = store.selectedProject else { return }
        let setup = ComposerModel(agent: nil, project: project)
        let chat = DeferredChat(project: project) { [weak setup] prompt in
            guard let setup else { throw SetupError(message: "This tab was closed") }
            if let issue = setup.blockingIssue { throw SetupError(message: issue) }
            return Self.startChat(setup.agent, project, LaunchPreference(model: setup.model, effort: setup.effort), prompt)
        }
        setup.onLaunch = { [weak chat] request in
            guard !request.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw SetupError(message: "Write a first message")
            }
            try chat?.start(request.prompt)
        }
        let session = Session(setup: setup, project: project, chat: chat)
        // Esc closes a session that never started, unless it holds a draft.
        setup.onFinished = { [weak self, weak session] launched in
            if !launched, let session, !session.hasDraft { self?.store.close(session) }
        }
        store.add(session)
        window?.makeKeyAndOrderFront(nil)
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
            let project = store.open(Project(path: entry.project, lastOpened: nil, isFavorite: false))
            let preference = LaunchPreference(model: entry.model, effort: entry.effort)
            let chat = DeferredChat(restoring: entry.id, project: project) { prompt in
                Self.startChat(agent, project, preference, prompt, resuming: entry.id)
            }
            let session = Session(agent: agent, project: project, preference: preference, chat: chat)
            store.add(session)
            Task { chat.restored(await SessionHistory.load(id: entry.id, agent: agent)) }
        }
        if let selected = store.sessions.first(where: { $0.saved?.id == saved.selected }) { store.select(selected) }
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

    /// Runs the login command in its own window, one per account.
    private func signIn(_ agent: AgentID) {
        if let open = signIns[agent] { open.window.makeKeyAndOrderFront(nil); return }
        guard let script = try? SessionLauncher.stageLogin(agent) else { return }
        // `-l` loads the login profile so Homebrew/npm paths are found when the
        // app was started from Finder.
        let terminal = TerminalProcess(executable: "/bin/zsh", args: ["-l", script.path], directory: NSHomeDirectory())
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 720, height: 440),
                         styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        w.title = "Sign in to \(agent.label)"
        w.isReleasedWhenClosed = false
        w.contentView = terminal.view
        w.delegate = self
        w.center()
        signIns[agent] = (w, terminal)
        // After an error the window stays, so the message can be read.
        terminal.onExit = { [weak w] code in if code == 0 { w?.close() } }
        w.makeKeyAndOrderFront(nil)
        w.makeFirstResponder(terminal.view)
    }

    func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? NSWindow else { return }
        if closing === settingsWindow { settingsWindow = nil }
        if let agent = signIns.first(where: { $0.value.window === closing })?.key {
            signIns.removeValue(forKey: agent)?.terminal.stop()
        }
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        let needsProject: [Selector?] = [#selector(newSession), #selector(newTerminal), #selector(removeSelectedProject)]
        return !needsProject.contains(item.action) || store.selectedProject != nil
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
        func item(_ title: String, _ action: Selector, _ key: String) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.target = self
            return item
        }
        add("AgentPier", [item("Settings…", #selector(showSettings), ","),
                          NSMenuItem(title: "Quit AgentPier", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")])
        add("Project", [item("Add Project…", #selector(addProject), "o"),
                        item("Remove Project…", #selector(removeSelectedProject), "")])
        add("Tab", [item("New Session", #selector(newSession), "n"),
                    item("New Terminal", #selector(newTerminal), "t"),
                    .separator(),
                    item("Close Tab", #selector(closeTab), "w")])
        add("Edit", [
            NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"),
            NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "Z"),
            .separator(),
            NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"),
            NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"),
            NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"),
            NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"),
        ])
        add("View", [item("Toggle Terminal Panel", #selector(toggleSidePanel), "j")])
        add("Window", [NSMenuItem(title: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "W")])
        return main
    }
}
