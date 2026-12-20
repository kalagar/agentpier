import AppKit
import SwiftUI

/// Standalone desktop mode: a workspace window (session sidebar + embedded
/// terminals). ⌘N opens the existing Session Composer window to add a session.
@MainActor
final class WorkspaceController: NSObject, NSWindowDelegate {
    private let store = SessionStore()
    private var window: NSWindow?
    private var composerWindow: ComposerWindow?
    private var settingsWindow: NSWindow?

    func start() {
        NSApp.setActivationPolicy(.regular)
        NSApp.mainMenu = makeMenu()

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 780),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = "Multi-Agent"
        window.contentView = NSHostingView(rootView: WorkspaceView(store: store) { [weak self] in self?.newSession() })
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("Workspace")
        window.center()
        window.makeKeyAndOrderFront(nil)
        self.window = window
        NSApp.activate()
    }

    @objc func newSession() {
        if let composerWindow { composerWindow.makeKeyAndOrderFront(nil); return }
        let model = ComposerModel(agent: nil)
        model.onLaunch = { [weak self] request in
            guard request.project.exists else {
                throw LaunchError.projectMissing(request.project.abbreviatedPath)
            }
            let provider = request.agent.provider
            let arguments = Providers.provider(for: provider)
                .launchArguments(model: request.model, effort: request.effort)
            let chat: any AgentChat = provider == .claude
                ? ClaudeChat(agent: request.agent, directory: request.project.path,
                             arguments: arguments, prompt: request.prompt)
                : CodexChat(agent: request.agent, directory: request.project.path,
                            arguments: arguments, prompt: request.prompt)
            self?.store.add(Session(title: request.project.name, agent: request.agent,
                                    project: request.project, chat: chat))
        }
        model.onFinished = { [weak self] _ in self?.composerWindow?.close() }
        model.onBrowse = { [weak self] in self?.browse(model) }

        let composer = ComposerWindow(model: model)
        composer.delegate = self
        composer.contentView = NSHostingView(rootView: ComposerView(model: model))
        composer.setContentSize(NSSize(width: 880, height: 680))
        composer.center()
        composer.makeKeyAndOrderFront(nil)
        composerWindow = composer
    }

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
        store.add(Session(title: "Sign in", agent: agent, project: home, scriptPath: script.path))
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        let closing = notification.object as? NSWindow
        if closing === composerWindow { composerWindow = nil }
        if closing === settingsWindow { settingsWindow = nil }
    }

    private func browse(_ model: ComposerModel) {
        guard let composerWindow else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Select"
        panel.message = "Choose a project folder"
        panel.beginSheetModal(for: composerWindow) { response in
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
        add("Multi-Agent", [prefs, NSMenuItem(title: "Quit Multi-Agent", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")])
        add("Session", [new])
        add("Edit", [
            NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"),
            NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"),
            NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"),
        ])
        add("Window", [NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")])
        return main
    }
}
