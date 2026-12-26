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
        window.contentView = NSHostingView(rootView: WorkspaceView(store: store, panel: panel) { [weak self] in self?.newSession() })
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("Workspace")
        window.center()
        window.makeKeyAndOrderFront(nil)
        self.window = window
        NSApp.activate()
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
            let agent = setup.agent
            let arguments = Providers.provider(for: agent.provider)
                .launchArguments(model: setup.model, effort: setup.effort)
            return agent.provider == .claude
                ? ClaudeChat(agent: agent, directory: project.path, arguments: arguments, prompt: prompt)
                : CodexChat(agent: agent, directory: project.path, arguments: arguments, prompt: prompt)
        }
        setup.onLaunch = { [weak chat] request in
            guard !request.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw SetupError(message: "Write a first message")
            }
            try chat?.start(request.prompt)
        }
        let session = Session(setup: setup, chat: chat)
        // Esc on a session that never started closes it.
        setup.onFinished = { [weak self, weak session] launched in
            if !launched, let session { self?.store.close(session) }
        }
        store.add(session)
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
            NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"),
            NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"),
            NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"),
        ])
        add("View", [terminal])
        add("Window", [NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")])
        return main
    }
}
