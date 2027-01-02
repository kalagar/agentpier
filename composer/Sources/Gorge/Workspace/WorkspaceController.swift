import AppKit
import SwiftUI

/// Standalone desktop mode: a workspace window with projects in the sidebar and
/// a row of chats per project, each with its own tabs in the side panel.
@MainActor
final class WorkspaceController: NSObject, NSWindowDelegate, NSMenuItemValidation {
    let store: SessionStore
    private let panel = SidePanel(width: PreferencesStore().data.sidePanelWidth)
    private let past: PastConversations
    private var window: NSWindow?
    private var attention: Attention?
    /// Closed by the user, not minimized or hidden with the app.
    private var windowClosed = false
    /// Nothing asks about open cards again: the user agreed to lose them, or the
    /// app quits by itself behind a closed window.
    private var cardsGivenUp = false
    private var settingsWindow: NSWindow?
    /// Keeps the usage in the Settings window current while it is open.
    private var settingsRefresh: Task<Void, Never>?
    private var search: PalettePanel?
    private var usage: OverlayPanel?
    private var restOfPress: Any?
    private var quitWarning: (panel: NSPanel, timer: Task<Void, Never>)?
    /// Tabs whose agent from the last run could not be ended.
    private var blocked: Set<UUID>
    /// Short, because the composer shows one line.
    static let blockedText = "An agent from the last run still works here and could not be ended. "
        + "Reopen Gorge to try again."
    private let auth = AuthModel()
    private var signIns: [AgentID: (window: NSWindow, terminal: TerminalProcess)] = [:]

    /// The self-check passes its own values.
    init(store: SessionStore? = nil, past: PastConversations? = nil, blocked: Set<UUID> = []) {
        self.store = store ?? SessionStore()
        self.past = past ?? PastConversations()
        self.past.folders = { [weak store = self.store] path in
            store?.remember(worktrees: await GitRepo.worktrees(path).map { PastReader.canonical($0.folder) }
                .filter { $0 != PastReader.canonical(path) }, of: path)
            return [path] + (store?.worktrees[path] ?? [])
        }
        self.blocked = blocked
        super.init()
        self.store.onSelect = { [weak panel] in panel?.maximized = false }
    }

    func start() {
        // Before the window opens, so no message can be sent beside a leftover agent.
        blocked = AgentRecords.endLeftovers()
        Task.detached(priority: .background) { ProjectSnapshots.prune() }
        NSApp.mainMenu = makeMenu()

        let window = Self.makeWindow()
        window.contentView = NSHostingView(rootView: WorkspaceView(
            store: store, panel: panel, past: past, auth: auth,
            onAddProject: { [weak self] in self?.addProject() },
            onRemoveProject: { [weak self] in self?.remove($0) },
            onNewSession: { [weak self] in self?.newSession() },
            onNewSideTab: { [weak self] in self?.newSideTab($0) },
            onClose: { [weak self] in self?.close($0) },
            onCloseSide: { [weak self] in self?.close($0, beside: $1) },
            onNewChat: { [weak self] in self?.newChat(from: $0) },
            onFork: { [weak self] in self?.fork($0, from: $1) },
            onOpenPast: { [weak self] in self?.open($0, in: $1) },
            onSearch: { [weak self] in self?.showSearch(in: $0) },
            onSettings: { [weak self] in self?.showSettings() },
            onUsage: { [weak self] in self?.showUsage(of: $0) },
            onSignIn: { [weak self] in self?.signIn($0) },
            onMcp: { [weak self] in self?.showMcp() },
            onTasks: { [weak self] in self?.showTasks() },
            onSplit: { [weak self] in self?.split($0, $1) },
            onIncoming: { [weak self] in self?.answerIncoming($0, start: $1) }))
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.setFrameAutosaveName("Workspace")
        window.center()
        window.makeKeyAndOrderFront(nil)
        self.window = window
        store.onLeave = { [weak window] in window?.makeFirstResponder(nil) }
        restore()
        store.keepSaved()
        attention = Attention(store: store, window: window) { [weak self] session in
            guard let self else { return }
            store.select(session)
            showIfClosed()
            comeForward()
            NSApp.activate()
        }
        quitWhenDone()
        NSApp.activate()
    }

    /// The content goes up to the top edge, with the tabs beside the window's buttons.
    static func makeWindow() -> NSWindow {
        let window = WorkspaceWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 780),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = "Gorge"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        // Empty: it only makes the title bar as high as the tabs, so the window's buttons are level with them.
        window.toolbar = NSToolbar()
        window.toolbarStyle = .unifiedCompact
        window.backgroundColor = NSColor(Theme.Palette.sidebarBackground)
        window.keepButtonsLevel()
        return window
    }

    /// Includes subagents. An open Codex card alone does not count; see `openCard`.
    var isWorking: Bool { store.sessions.contains(where: \.busy) }

    /// Quits once the last agent finishes behind a closed window, so the hidden
    /// app does not block the cmux launcher.
    private func quitWhenDone() {
        let working = withObservationTracking { isWorking } onChange: { [weak self] in
            Task { @MainActor in self?.quitWhenDone() }
        }
        guard !working else { return }
        Task {
            // A queued message starts its turn shortly after the last one ends.
            try? await Task.sleep(for: .seconds(3))
            guard windowClosed, window?.isVisible == false, !isWorking,
                  settingsWindow == nil, signIns.isEmpty, NSApp.modalWindow == nil else { return }
            cardsGivenUp = true
            NSApp.terminate(nil)
        }
    }

    func stopAll() {
        store.saveForQuit()
        if let width = panel.latestWidth { PreferencesStore().recordSidePanelWidth(width) }
        store.sessions.forEach { $0.stop() }
        signIns.values.forEach { $0.terminal.stop() }
    }

    func showIfClosed() {
        guard let window, !window.isVisible, !window.isMiniaturized else { return }
        (windowClosed, cardsGivenUp) = (false, false)
        window.makeKeyAndOrderFront(nil)
    }

    enum QuitPress { case quit, warn, ignore }

    /// A held key is one press, and the mouse needs no second one.
    static func quitPress(keyboard: Bool, held: Bool, warned: Bool) -> QuitPress {
        !keyboard ? .quit : held ? .ignore : warned ? .quit : .warn
    }

    /// "Quit Gorge" and ⌘Q.
    @objc private func quit() {
        let event = NSApp.currentEvent
        let keyboard = event?.type == .keyDown && event?.modifierFlags.contains(.command) == true
        let press = Self.quitPress(keyboard: keyboard, held: keyboard && event?.isARepeat == true,
                                   warned: quitWarning != nil)
        guard press != .ignore else { return }
        dropQuitWarning()
        if press == .quit { return NSApp.terminate(nil) }
        let panel = Self.quitWarningPanel(over: window?.screen)
        quitWarning = (panel, Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { self?.dropQuitWarning() }
        })
    }

    private func dropQuitWarning() {
        quitWarning?.timer.cancel()
        quitWarning?.panel.orderOut(nil)
        quitWarning = nil
    }

    /// A window of its own, so it also shows while the workspace is closed.
    private static func quitWarningPanel(over screen: NSScreen?) -> NSPanel {
        let text = "Press ⌘Q again to quit"
        let content = NSHostingView(rootView: Text(text)
            .font(.title2)
            .foregroundStyle(Theme.Palette.textPrimary)
            .padding(.horizontal, 28).padding(.vertical, 18)
            .background(Theme.Palette.popoverBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.popover)))
        let panel = NSPanel(contentRect: NSRect(origin: .zero, size: content.fittingSize),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.contentView = content
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .floating
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        if let visible = (screen ?? NSScreen.main)?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: visible.midX - panel.frame.width / 2, y: visible.midY - panel.frame.height / 2))
        }
        panel.orderFrontRegardless()
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
        return panel
    }

    /// True when nothing would be lost, or the user agrees to lose it. Tabs and
    /// unsent text come back, so they need no question unless saving fails.
    func confirmQuit() -> Bool {
        store.save()
        let unsaved = store.unsavedDrafts
        let lost = [Self.workingText(store.sessions), cardsGivenUp ? nil : Self.cardText(store.sessions),
                    unsaved == 0 ? nil : "Gorge could not save its tabs. \(Self.draftText(unsaved))"].compactMap { $0 }
        return lost.isEmpty || Self.confirm("Quit Gorge?", lost.joined(separator: " "), action: "Quit")
    }

    private static func draftText(_ count: Int) -> String {
        count == 1 ? "1 unsent draft will be lost." : "\(count) unsent drafts will be lost."
    }

    private static func workingText(_ sessions: [Session]) -> String? {
        let busy = sessions.filter(\.busy).count
        guard busy > 0 else { return nil }
        return busy == 1 ? "1 agent is still working and will stop." : "\(busy) agents are still working and will stop."
    }

    private static func cardText(_ sessions: [Session], _ result: String = "Open cards will be lost.") -> String? {
        let cards = sessions.compactMap(\.openCard)
        return cards.isEmpty ? nil : (cards + [result]).joined(separator: " ")
    }

    /// Names one command, and counts several.
    static func commandText(_ names: [String]) -> String? {
        switch names.count {
        case 0: nil
        case 1: "\(names[0]) is still running and will stop."
        default: "\(names.count) terminal commands are still running and will stop."
        }
    }

    private static func commands(in chats: [Session]) -> [String] {
        chats.flatMap(\.sideTabs).flatMap { $0.shell?.jobs ?? [] }.map(\.name)
    }

    /// For a command that shows its result in the workspace.
    private func comeForward() {
        closeSearch()
        closeUsage()
        window?.makeKeyAndOrderFront(nil)
    }

    // MARK: Projects

    /// ⌘O: choose a folder; one that is already listed is only selected.
    @objc func addProject() {
        guard let window, window.attachedSheet == nil else { return }
        comeForward()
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
        closeSearch() // It may show only this project.
        let drafts = store.draftCount(in: project)
        let tabs = store.tabs(of: project), commands = Self.commandText(Self.commands(in: tabs))
        let detail = [Self.workingText(tabs), commands, Self.cardText(tabs), drafts == 0 ? nil : Self.draftText(drafts),
                      "Its tabs will close. The folder and its conversations stay on disk."]
        guard Self.confirm("Remove \(project.name)?", detail.compactMap { $0 }.joined(separator: " "),
                           action: "Remove Project", cancelFirst: commands != nil) else { return }
        store.remove(project)
    }

    // MARK: Search

    /// ⌘K opens the search, or closes it.
    @objc func toggleSearch() {
        if let event = NSApp.currentEvent, event.type == .keyDown, event.isARepeat { return }
        closeUsage()
        if search == nil { showSearch() } else { closeSearch() }
    }

    /// With a project: only its past conversations.
    private func showSearch(in scope: Project? = nil) {
        guard search == nil, let window, window.attachedSheet == nil else { return }
        window.makeKeyAndOrderFront(nil)
        store.selected?.setup?.popover = nil
        // The project in front comes first.
        past.refresh(all: scope.map { [$0] } ?? store.projects.filter { $0.path == store.selectedPath } + store.projects.filter { $0.path != store.selectedPath })
        search = PalettePanel(palette: SearchPalette(store: store, past: past, scope: scope), over: window,
                              onOpen: { [weak self] in self?.choose($0, newTab: $1) },
                              onClose: { [weak self] in self?.closeSearch() })
    }

    private func closeSearch() {
        guard let search else { return }
        self.search = nil // First: the workspace becomes the key window meanwhile, which closes the search.
        search.dismiss()
        window?.makeKey()
        dropRestOfPress()
    }

    // MARK: Usage

    /// `/usage` in a chat.
    private func showUsage(of agent: AgentID) {
        guard usage == nil, search == nil, let window, window.attachedSheet == nil else { return }
        let close = { [weak self] in self?.closeUsage() ?? () }
        usage = OverlayPanel("Usage", over: window, onClose: close, view: UsageView(model: UsageModel(agent: agent), onClose: close))
    }

    private func closeUsage() {
        guard let usage else { return }
        self.usage = nil // First, as for the search.
        usage.dismiss()
        window?.makeKey()
        dropRestOfPress()
    }

    private func choose(_ entry: SearchPalette.Entry, newTab: Bool) {
        closeSearch()
        open(entry.target, newTab: newTab)
    }

    func open(_ target: SearchPalette.Target, newTab: Bool) {
        switch target {
        case .tab(let session): store.select(session)
        case .project(let project): store.select(path: project.path)
        case .past(let conversation, let project): open(conversation, in: project, newTab: newTab)
        case .action(.newSession): newSession()
        case .action(.newTerminal): newTerminal()
        case .action(.reopenTab): reopenTab()
        case .action(.addProject): addProject()
        }
    }

    /// A held Return would send the text of the tab that opens, and a double
    /// click would press what is under the search.
    private func dropRestOfPress() {
        guard restOfPress == nil else { return }
        restOfPress = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { [weak self] event in
            if event.type == .keyDown ? event.isARepeat : event.clickCount > 1 { return nil }
            if let monitor = self?.restOfPress { NSEvent.removeMonitor(monitor) }
            self?.restOfPress = nil
            return event
        }
    }

    // MARK: Tabs

    /// ⌘W: closes the side panel tab with the keyboard, or else the chat in
    /// front, or the window when it is not the workspace.
    @objc func closeTab() {
        guard let key = NSApp.keyWindow, key !== window else {
            guard window?.isKeyWindow == true, let chat = store.selected else { return }
            if let tab = panel.keyboardTab(of: chat) {
                close(tab, beside: chat)
            } else if panel.maximized {
                panel.maximized = false // Without tabs. The hidden chat must not close.
            } else if chat.pinned {
                NSSound.beep() // Only its menu closes it.
            } else {
                close(chat)
            }
            return
        }
        key.performClose(nil)
    }

    /// ⌘T
    @objc func newTerminal() { newSideTab(.terminal) }

    /// `/mcp`: the chat's MCP tab, the one used last, or a new one.
    func showMcp() {
        guard let chat = store.selected, let tab = chat.lastMcpTab else { return newSideTab(.mcp) }
        chat.select(tab)
        panel.shown = true
        panel.focus(tab)
    }

    /// The chat's list of background tasks, or a new one.
    func showTasks() {
        guard let chat = store.selected, let tab = chat.sideTabs.first(where: { $0.kind == .tasks }) else { return newSideTab(.tasks) }
        chat.select(tab)
        panel.shown = true
        panel.focus(tab)
    }

    /// Beside the selected chat, or beside a new one.
    func newSideTab(_ kind: SideTab.Kind) {
        guard let project = store.selectedProject else { return }
        store.folderChecks += 1
        let maximized = panel.maximized
        if store.selected == nil { store.add(unstartedSession(in: project)) }
        panel.maximized = maximized // The tab was asked for, not its new chat.
        guard let chat = store.selected, chat.offers(kind) else { return }
        let tab = addSideTab(kind, beside: chat)
        panel.shown = true
        panel.focus(tab)
        comeForward()
    }

    @discardableResult
    private func addSideTab(_ kind: SideTab.Kind, id: UUID = UUID(), address: String? = nil, forAgent: Bool = false,
                            beside chat: Session) -> SideTab {
        let tab = SideTab(id: id, kind, in: chat.place, address: address,
                          sideChat: kind == .sideChat ? chat.newSideChat() : nil, forAgent: forAgent)
        tab.onEnd = { [weak self, weak chat, weak tab] in
            if let chat, let tab { self?.drop(tab, beside: chat) }
        }
        chat.add(tab)
        return tab
    }

    private func close(_ tab: SideTab, beside chat: Session) {
        if let running = Self.commandText(tab.shell?.jobs.map(\.name) ?? []) {
            guard Self.confirm("Close this terminal?", running, action: "Close Terminal", cancelFirst: true) else { return }
        }
        drop(tab, beside: chat)
    }

    private func drop(_ tab: SideTab, beside chat: Session) {
        let hadKeyboard = chat === store.selected && panel.keyboardTab(of: chat) === tab
        chat.close(tab)
        if hadKeyboard {
            panel.rowFocused = false // SwiftUI may not report that the ring went with its tab.
            if let next = chat.sideTab { panel.focus(next) }
        }
        refreshPast(chat.project) // An agent may have run in it.
    }

    private func close(_ session: Session) {
        let commands = Self.commandText(Self.commands(in: [session]))
        let lost = [session.busy ? "\(session.agent.label) is still working and will stop." : nil,
                    commands, Self.cardText([session])].compactMap { $0 }
        guard lost.isEmpty || Self.confirm("Close this chat?", lost.joined(separator: " "), action: "Close Chat",
                                           cancelFirst: commands != nil) else { return }
        if let waiting = session.incoming {
            session.incoming = nil
            tell(waiting.from, .failure, "\(session.agent.label) · other chat", "That chat was closed.", from: nil)
        }
        guard GitRepo.owns(session.folder), session.place.exists else { return finishClosing(session) }
        Task { await closeWorktreeChat(session) }
    }

    /// Offers to remove the chat's worktree, if Gorge created it, no other
    /// open chat uses it and nothing in it would be lost.
    private func closeWorktreeChat(_ session: Session) async {
        let worktrees = await GitRepo.worktrees(session.folder)
        let folder = PastReader.canonical(session.folder)
        func inside(_ path: String, _ root: String) -> Bool {
            let (path, root) = (PastReader.canonical(path), PastReader.canonical(root))
            return path == root || path.hasPrefix(root + "/")
        }
        guard let tree = worktrees.first(where: { $0.linked && inside(folder, $0.root) }), GitRepo.owns(tree.root),
              !store.sessions.contains(where: { $0 !== session && inside($0.folder, tree.root) })
        else { return finishClosing(session) }
        let unsaved = await GitRepo.unsaved(tree.root)
        // Closed while git was working.
        guard store.sessions.contains(where: { $0 === session }) else { return }
        guard unsaved == [] else {
            let found = unsaved.map { "It has \($0.joined(separator: " and ")). " } ?? "Git cannot check it. "
            if Self.confirmKept(tree.name, found) { finishClosing(session) }
            return
        }
        guard let remove = Self.offerRemoval(tree.name) else { return }
        finishClosing(session)
        // Checked again: the agent may have written while the question was open.
        guard remove else { return }
        if await GitRepo.unsaved(tree.root) != [] {
            return Self.explain("The worktree \"\(tree.name)\" stays", "Something in it changed.")
        }
        if let why = await GitRepo.removeWorktree(tree.root, of: session.project.path) {
            Self.explain("The worktree \"\(tree.name)\" stays", why)
        }
    }

    private static func confirmKept(_ name: String, _ found: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = "The worktree \"\(name)\" stays"
        alert.informativeText = found + "You can continue this chat from Earlier."
        alert.addButton(withTitle: "Close Chat")
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"
        return alert.runModal() == .alertFirstButtonReturn
    }

    /// Nil: the chat stays open. Return keeps the worktree, so it never removes anything.
    private static func offerRemoval(_ name: String) -> Bool? {
        let alert = NSAlert()
        alert.messageText = "Remove the worktree \"\(name)\"?"
        alert.informativeText = "It has no unsaved work. The chat stays under Earlier, but you can only read it once the worktree is removed."
        alert.addButton(withTitle: "Keep Worktree")
        alert.addButton(withTitle: "Remove Worktree").hasDestructiveAction = true
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"
        switch alert.runModal() {
        case .alertFirstButtonReturn: return false
        case .alertSecondButtonReturn: return true
        default: return nil
        }
    }

    private func finishClosing(_ session: Session) {
        store.close(session)
        if session.chat.sessionID != nil || !session.sideTabs.isEmpty { refreshPast(session.project) }
    }

    private func refreshPast(_ project: Project) {
        past.refresh(project)
        // The agent may write its last words while it ends.
        Task {
            try? await Task.sleep(for: .seconds(5))
            past.refresh(project)
        }
    }

    /// Opens a past conversation. Nothing runs until the user sends a message.
    /// `newTab`: also where an unused tab is in front.
    func open(_ conversation: PastConversation, in project: Project, newTab: Bool = false) {
        if let tab = store.tab(of: conversation) { return store.select(tab) }
        // Its closed tab may hold unsent text, and must not come back as a second one.
        let closed = store.takeClosed(conversation)
        var tab = closed?.tab ?? SavedTab(id: UUID(), project: project.path, agent: conversation.agent, conversation: conversation.id, folder: conversation.folder)
        // Copilot and Gemini tell both when the conversation loads, also after a turn in a terminal.
        if conversation.agent.provider.speaksACP { (tab.model, tab.effort) = (nil, nil) }
        tab.model = conversation.model ?? tab.model
        if let model = tab.model, conversation.agent.provider == .claude {
            tab.model = ClaudeProvider.withContext(model, default: ClaudeProvider().defaults(for: conversation.agent, catalog: nil).modelID)
        }
        tab.effort = conversation.effort ?? tab.effort
        let session = session(for: tab, in: project, text: closed?.text ?? "", attachments: closed?.attachments ?? [], skills: closed?.skills ?? [])
        // Not selected first: a tab that is only passed must not take the keyboard or count as seen.
        if !newTab, let front = store.front(in: project), front.isUnused, front.setup?.isLaunching != true {
            store.replace(front, with: session)
        } else {
            store.add(session)
        }
        loadConversation(of: session)
    }

    /// ⇧⌘T
    @objc func reopenTab() {
        guard let last = store.takeLastClosed() else { return }
        let project = store.open(Project(path: last.tab.project, lastOpened: nil, isFavorite: false))
        let session = session(for: last.tab, in: project, text: last.text, attachments: last.attachments ?? [], skills: last.skills)
        store.add(session)
        loadConversation(of: session)
        comeForward()
    }

    /// `cancelFirst`: Return cancels, so that it never ends a command.
    private static func confirm(_ title: String, _ detail: String, action: String, cancelFirst: Bool = false) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        alert.addButton(withTitle: action).hasDestructiveAction = true
        let cancel = alert.addButton(withTitle: "Cancel")
        guard cancelFirst else { return alert.runModal() == .alertFirstButtonReturn }
        alert.buttons[0].keyEquivalent = ""
        cancel.keyEquivalent = "\r"
        // A button has only one key, and Cancel also needs Esc.
        let escape = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.keyCode == 53 else { return event }
            cancel.performClick(nil)
            return nil
        }
        defer { if let escape { NSEvent.removeMonitor(escape) } }
        return alert.runModal() == .alertFirstButtonReturn
    }

    /// ⌘N: open a tab showing the composer ("What are we building today?").
    /// The agent starts with the first message, which turns the view into the
    /// chat.
    @objc func newSession() {
        guard let project = store.selectedProject else { return }
        store.add(unstartedSession(in: project))
        past.refresh(project)
        comeForward()
    }

    private func unstartedSession(id: UUID = UUID(), agent: AgentID? = nil, in project: Project,
                                  folder: String? = nil) -> Session {
        let setup = ComposerModel(agent: agent, project: project, worktree: folder)
        let place = folder.map { Project(path: $0, lastOpened: nil, isFavorite: false) } ?? project
        let isBlocked = blocked.contains(id)
        if isBlocked { setup.errorMessage = Self.blockedText }
        let chat = DeferredChat(project: place, unavailable: isBlocked ? Self.blockedText : nil) { [weak setup] prompt in
            if isBlocked { throw SetupError(message: Self.blockedText) }
            guard let setup else { throw SetupError(message: "This tab was closed") }
            if let issue = setup.blockingIssue { throw SetupError(message: issue) }
            return try Self.startChat(setup.agent, place, LaunchPreference(model: setup.model, effort: setup.effort),
                                  setup.permission, prompt, tab: id)
        }
        setup.onUsage = { [weak self] in self?.showUsage(of: $0) }
        setup.onSignIn = { [weak self] in self?.signIn($0) }
        setup.onMcp = { [weak self] in self?.showMcp() }
        setup.onLaunch = { [weak chat] request in
            let draft = Draft(text: request.prompt, attachments: request.attachments, skills: request.skills)
            guard !draft.isEmpty else { throw SetupError(message: "Write a first message") }
            try chat?.start(draft)
        }
        chat.inWorktree = folder != nil
        let session = Session(id: id, setup: setup, project: project, chat: chat)
        addSwitchers(to: session)
        // Esc closes a session that never started, unless it holds a draft or a side panel tab.
        setup.onFinished = { [weak self, weak session] launched in
            if !launched, let session, session.isUnused { self?.store.close(session) }
        }
        return session
    }

    /// For a conversation that cannot continue: the same choices in a new tab,
    /// which takes the unsent text. Nothing is sent.
    func newChat(from old: Session) {
        let choice = LaunchPreference(model: old.saved.model, effort: old.saved.effort)
        let session = unstartedSession(agent: old.agent, in: old.project,
                                       folder: old.folder != old.project.path && old.place.exists ? old.folder : nil)
        session.setup?.restore(choice, prompt: old.chatDraft, attachments: old.chatAttachments, skills: old.chatSkills)
        old.chatDraft = ""
        old.chatAttachments = []
        old.chatSkills = []
        session.voice.id = old.voice.id
        store.add(session)
    }

    /// A new chat with the same choices, in front, that continues from a message.
    /// An own message is cut off and goes back to the message box.
    func fork(_ old: Session, from item: ChatItem) {
        let text = item.kind == .user ? item.text : ""
        let chat = old.chat
        let source = chat.resumableID ?? chat.fork?.source
        guard let source, old.agent.provider == .claude || old.agent.provider == .codex else {
            return forkAsText(old, from: item)
        }
        let upTo = chat.resumableID == nil ? chat.fork?.at : nil
        guard let pick = ChatFork.pick(chat.items, item.id) else { return chat.explain(Self.noFork) }
        Task { [weak self] in
            let segments = await SessionHistory.segments(id: source, agent: old.agent, upTo: upTo)
            guard let self, store.sessions.contains(where: { $0 === old }) else { return }
            switch segments.flatMap({ ChatFork.cut($0, pick) }) {
            case nil:
                chat.explain(Self.noFork)
            case .start:
                forkUnstarted(old, prompt: text)
            case .after(let at):
                let saved = old.saved
                let tab = SavedTab(id: UUID(), project: old.project.path, agent: old.agent, model: saved.model, effort: saved.effort,
                                   permission: saved.permission, voice: saved.voice,
                                   folder: saved.folder, fork: ForkPoint(source: source, at: at))
                let new = session(for: tab, in: old.project, text: text)
                new.forkedFrom = PastConversation.key(old.agent, source)
                store.add(new)
                loadConversation(of: new)
            }
        }
    }

    private static let noFork = "This message cannot be forked from: the saved conversation does not have it."

    private func forkUnstarted(_ old: Session, prompt: String) {
        let choice = LaunchPreference(model: old.saved.model, effort: old.saved.effort)
        let session = unstartedSession(agent: old.agent, in: old.project,
                                       folder: old.folder != old.project.path && old.place.exists ? old.folder : nil)
        let level = old.chat.permission.flatMap { $0 == .unknown ? nil : $0 }
        session.setup?.restore(choice, permission: level, prompt: prompt, attachments: [])
        session.voice.id = old.voice.id
        store.add(session)
    }

    /// Where the agent cannot fork, or has saved nothing yet: the conversation as
    /// the unsent first message of a new chat.
    private func forkAsText(_ old: Session, from item: ChatItem) {
        let own = item.kind == .user
        var items = old.chat.items
        if own, let index = items.firstIndex(where: { $0.id == item.id }) { items = Array(items[..<index]) }
        let said = ChatMarkdown.transcript(items, through: own ? items.last?.id : item.id, agent: old.agent.provider.name)
        let prompt = said.isEmpty ? "" : ChatMarkdown.forkPrompt(transcript: said)
        forkUnstarted(old, prompt: prompt + (own ? item.text : ""))
    }

    /// A new chat of `agent` in the folder of the chat it goes beside.
    func newChat(_ agent: AgentID, beside other: Session) -> Session {
        let session = unstartedSession(agent: agent, in: other.project,
                                       folder: other.folder != other.project.path && other.place.exists ? other.folder : nil)
        store.add(session)
        return session
    }

    /// The agent asked for a new chat and the user allowed it: the same account,
    /// folder, model and permissions, in front. Returns why it did not start.
    private func openChat(_ message: String, from old: Session) async -> String? {
        let choice = LaunchPreference(model: old.saved.model, effort: old.saved.effort)
        let session = unstartedSession(agent: old.agent, in: old.project,
                                       folder: old.folder != old.project.path ? old.folder : nil)
        let level = old.chat.permission.flatMap { $0 == .unknown ? nil : $0 } ?? .manual
        session.setup?.restore(choice, permission: level, prompt: message, attachments: [])
        session.voice.id = old.voice.id
        store.add(session)
        do { try session.chat.start(Draft(text: message)) } catch {
            session.setup?.errorMessage = error.localizedDescription
            return error.localizedDescription
        }
        session.setup?.prompt = ""
        // A program that is missing or refuses shows only after a moment.
        // ponytail: after 20 s a silent start counts as started.
        for _ in 0..<200 {
            if session.chat.answered { return nil }
            // Not busy without an answer: the turn was refused or failed.
            if !session.chat.started || session.chat.ended || !session.chat.busy || session.chat.items.last?.failedStart == true {
                return session.chat.items.last?.text ?? "The new chat did not start."
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return nil
    }

    /// The agent's tab comes to the front of its chat. The panel opens only for
    /// the chat on screen, so that another chat is not disturbed.
    private func useBrowser(_ action: AgentBrowser.Action, for session: Session) async -> AgentBrowser.Answer {
        await AgentBrowser.use(action, in: session, show: { tab in
            session.select(tab)
            if session === store.selected { panel.shown = true }
        }, open: { addSideTab(.browser, forAgent: true, beside: session) })
    }

    // MARK: Branch and worktree

    private func addSwitchers(to session: Session) {
        let actions = FolderActions(switchBranch: { [weak self, weak session] branch in
            guard let self, let session else { return }
            Task { await self.switchBranch(of: session, to: branch) }
        }, switchWorktree: { [weak self, weak session] tree in
            guard let self, let session else { return }
            Task { await self.move(session, to: tree) }
        }, allowsWorktree: { [weak session] in session?.agent.provider.speaksACP == false })
        session.chat.onOpenChat = { [weak self, weak session] message in
            guard let self, let session else { return "The first chat is closed." }
            return await openChat(message, from: session)
        }
        session.chat.onSendToOther = { [weak self, weak session] message in
            guard let self, let session else { return SendToOther.unavailable }
            return send(message, from: session)
        }
        session.chat.onBrowser = { [weak self, weak session] action in
            guard let self, let session else { return AgentBrowser.unavailable }
            return await useBrowser(action, for: session)
        }
        session.chat.browserElement = { [weak session] number in
            session?.sideTabs.first { $0.forAgent }?.page?.elements[number]
        }
        session.folderActions = actions
        session.setup?.folderActions = actions
        session.setup?.onLeaveWorktree = { [weak self, weak session] in
            guard let self, let session, !session.hasMessages else { return }
            rebuild(session, in: nil)
        }
        session.setup?.onNewWorktree = { [weak self, weak session] in
            guard let self, let session else { return }
            Task { await self.startInNewWorktree(session) }
        }
    }

    private static func explain(_ title: String, _ detail: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        alert.runModal()
    }

    /// A chat with messages leaves its work only once that is merged and pushed.
    /// False after saying why not.
    private func mayLeave(_ session: Session, _ title: String) async -> Bool {
        guard session.hasMessages else { return true }
        let working = "\(session.agent.label) is still working in this chat."
        if session.busy { Self.explain(title, working); return false }
        // A worktree that is gone holds nothing to lose, but the chat cannot be read from it either.
        guard session.place.exists else { Self.explain(title, "This chat's worktree no longer exists."); return false }
        if let why = await GitRepo.unfinished(session.folder) { Self.explain(title, why); return false }
        if session.busy { Self.explain(title, working); return false }
        return true
    }

    private func switchBranch(of session: Session, to branch: String) async {
        let title = "Cannot switch to \(branch)", folder = session.folder
        guard await mayLeave(session, title) else { return }
        let changed = await GitState.read(folder)?.changed ?? 0
        let working = store.sessions.filter { $0.folder == folder && $0.busy }
        let found = [working.first.map { "\($0.agent.label) is working in this folder." },
                     changed > 0 ? "The folder has \(GitRepo.count(changed, "uncommitted file"))." : nil].compactMap { $0 }
        if !found.isEmpty, !Self.confirm("Switch to \(branch)?", found.joined(separator: " "), action: "Switch Branch",
                                         cancelFirst: true) { return }
        if let why = await GitRepo.switchBranch(folder, to: branch) { Self.explain(title, why) }
        FolderStatus.shared.readGit(folder)
    }

    /// The same conversation in another folder: a new tab object in the old one's
    /// place. Nothing runs until the next message.
    private func move(_ session: Session, to tree: GitRepo.Worktree) async {
        let title = "Cannot move to \(tree.name)"
        // A new id would lift the block.
        if blocked.contains(session.id) { return Self.explain(title, Self.blockedText) }
        guard await mayLeave(session, title) else { return }
        if session.hasMessages, session.chat.resumableID == nil {
            return Self.explain(title, "This conversation cannot be reopened yet. Wait for the first answer.")
        }
        let lost = [Self.commandText(Self.commands(in: [session])),
                    session.sideTabs.contains { $0.kind == .sideChat } ? "Its side chats will close." : nil].compactMap { $0 }
        if !lost.isEmpty, !Self.confirm("Move to \(tree.name)?", lost.joined(separator: " "), action: "Move",
                                        cancelFirst: true) { return }
        // Closed or moved while git or an alert was waiting.
        guard store.sessions.contains(where: { $0 === session }) else { return }
        let folder = PastReader.canonical(tree.folder) == PastReader.canonical(session.project.path) ? nil : tree.folder
        rebuild(session, in: folder)
    }

    /// The first message of a chat with the Worktree switch on.
    private func startInNewWorktree(_ session: Session) async {
        guard let setup = session.setup else { return }
        func stay(_ why: String?) { (setup.isLaunching, setup.errorMessage) = (false, why) }
        // Its terminals restart in the worktree.
        if let running = Self.commandText(Self.commands(in: [session])),
           !Self.confirm("Start in a new worktree?", running, action: "Start", cancelFirst: true) { return stay(nil) }
        let (tree, why) = await GitRepo.addWorktree(session.project.path)
        guard let tree else { return stay("Could not create the worktree: \(why)") }
        // Listed under the project also once it is removed.
        store.remember(worktrees: [PastReader.canonical(tree.folder)], of: session.project.path)
        // Closed, or changed to Copilot, while git was working.
        guard store.sessions.contains(where: { $0 === session }), !session.agent.provider.speaksACP else {
            _ = await GitRepo.removeWorktree(tree.root, of: session.project.path)
            return stay(nil)
        }
        if !setup.skills.isEmpty {
            _ = await SuggestionCatalog.load(agent: session.agent, directory: tree.folder, inLauncher: false, force: true)
        }
        rebuild(session, in: tree.folder).setup?.start()
    }

    /// Nil: in the project folder.
    @discardableResult
    private func rebuild(_ session: Session, in folder: String?) -> Session {
        let project = session.project
        var tab = session.saved
        tab.id = UUID()
        tab.folder = folder
        if !session.hasMessages { tab.conversation = nil }
        let new = self.session(for: tab, in: project, text: session.unsent, attachments: session.unsentAttachments,
                               skills: session.unsentSkills)
        store.replace(session, with: new)
        loadConversation(of: new)
        return new
    }

    private static func startChat(_ agent: AgentID, _ project: Project, _ preference: LaunchPreference,
                                  _ permission: PermissionMode?,
                                  _ prompt: Draft, tab: UUID, resuming id: String? = nil,
                                  forking fork: ForkPoint? = nil) throws -> any AgentChat {
        if agent.provider.speaksACP {
            return ACPChat(kind: agent.provider, directory: project.path, model: preference.model, effort: preference.effort,
                               permission: permission ?? .manual, prompt: prompt, tab: tab, resuming: id)
        }
        guard agent.provider == .claude else {
            return CodexChat(agent: agent, directory: project.path, model: preference.model, effort: preference.effort,
                             permission: permission ?? .account, prompt: prompt, tab: tab, resuming: id, forking: fork)
        }
        let arguments = Providers.provider(for: agent.provider)
            .launchArguments(model: preference.model, effort: preference.effort)
        return try ClaudeChat(agent: agent, directory: project.path, arguments: arguments, permission: permission ?? .manual,
                          prompt: prompt, tab: tab, resuming: id, forking: fork)
    }

    /// A saved or closed tab, with fresh shells beside it. No agent starts until
    /// the user sends a message.
    func session(for tab: SavedTab, in project: Project, text: String, attachments: [Attachment] = [], skills: [Skill] = []) -> Session {
        let session = chat(for: tab, in: project, text: text, attachments: attachments, skills: skills)
        session.pinned = tab.pinned ?? false
        session.voice.id = tab.voice
        session.forkedFrom = tab.forkedFrom
        for side in tab.side ?? [] {
            if let kind = SideTab.Kind(rawValue: side.type) { addSideTab(kind, id: side.id, address: side.address, forAgent: side.agent == true, beside: session) }
        }
        if let front = session.sideTabs.first(where: { $0.id == tab.sideFront }) { session.select(front) }
        return session
    }

    private func chat(for tab: SavedTab, in project: Project, text: String, attachments: [Attachment], skills: [Skill]) -> Session {
        // New, for the terminals of an earlier version.
        guard let agent = tab.agent else { return unstartedSession(id: tab.id, in: project) }
        let place = tab.folder.map { Project(path: $0, lastOpened: nil, isFavorite: false) } ?? project
        let preference = LaunchPreference(model: tab.model, effort: tab.effort)
        let fork = tab.conversation == nil ? tab.fork : nil
        guard tab.conversation != nil || fork != nil else {
            let session = unstartedSession(id: tab.id, agent: agent, in: project, folder: tab.folder)
            session.setup?.restore(preference, permission: PermissionMode(saved: tab.permission, for: agent.provider), prompt: text, attachments: attachments, skills: skills)
            return session
        }
        // A removed account must not fall back to another one.
        let unavailable = blocked.contains(tab.id) ? Self.blockedText : agent.isConfigured ? nil : agent.missingText
        // As the chat was left, Bypass permissions and Full access too.
        let unsaved: PermissionMode? = switch agent.provider {
        case .claude: .accountSetting(for: agent, in: place.path)
        case .codex: .account
        case .copilot, .gemini: .manual
        }
        let permission: PermissionMode? = !agent.isConfigured ? nil
            : PermissionMode(saved: tab.permission, for: agent.provider) ?? unsaved
        weak var restored: DeferredChat?
        let conversation = tab.conversation
        let make: (Draft) throws -> any AgentChat = { prompt in
            if agent.provider.speaksACP, !prompt.attachments.isEmpty || !prompt.skills.isEmpty {
                throw SetupError(message: "\(agent.provider.name) chats support text messages.")
            }
            return try Self.startChat(agent, place, preference, restored?.permission, prompt, tab: tab.id,
                                      resuming: conversation, forking: fork)
        }
        let chat = if let fork {
            DeferredChat(forking: fork, agent: agent, project: place, unavailable: unavailable, permission: permission, make: make)
        } else {
            DeferredChat(restoring: conversation!, agent: agent, project: place,
                         stopped: tab.stopped, unavailable: unavailable, permission: permission, make: make)
        }
        restored = chat
        chat.inWorktree = tab.folder != nil
        let session = Session(id: tab.id, agent: agent, project: project, preference: preference, chat: chat)
        addSwitchers(to: session)
        session.chatDraft = text
        session.chatAttachments = attachments
        session.chatSkills = skills
        return session
    }

    /// Reads the earlier messages in the background, if the tab has any.
    @discardableResult
    private func loadConversation(of session: Session) -> Task<Void, Never> {
        Task {
            let chat = session.chat
            let fork = chat.resumableID == nil ? chat.fork : nil
            guard let id = chat.resumableID ?? fork?.source else { return }
            if chat.permission == .account {
                Task { [weak chat] in
                    if let mode = await PermissionMode.askCodex(session.agent, in: session.folder) { chat?.accountPermission(mode) }
                }
            }
            let loaded = await SessionHistory.load(id: id, agent: session.agent, directory: session.folder, upTo: fork?.at)
            chat.restored(loaded)
            if loaded.missing { past.refresh(session.project) } // It may still be listed.
        }
    }

    /// Reopens the projects and tabs of the last run.
    @discardableResult
    func restore() -> Task<Void, Never> {
        var (saved, drafts, aside) = store.load()
        let hadTerminals = saved.tabs?.contains(where: \.isTerminal) ?? false
        saved.moveTerminals(with: drafts)
        AccountRegistry.remembered = saved.accounts ?? []
        aside.forEach { RestoreLog.record("saved state could not be read, kept as \($0)") }

        saved.projects?.forEach { store.remember(worktrees: $0.worktrees ?? [], of: $0.path) }
        func listed(_ path: String) -> Project { store.open(Project(path: path, lastOpened: nil, isFavorite: false)) }
        let unsent = Dictionary(drafts.map { ($0.tab.id, $0) }) { $1 }
        saved.projects?.forEach {
            let project = listed($0.path)
            store.colour(project, $0.colour.flatMap(AccountColour.init))
        }
        store.restore(pins: saved.pins ?? [], forks: saved.forks ?? [:])
        let tabs = saved.tabs(with: drafts)
        for tab in tabs {
            store.add(session(for: tab, in: listed(tab.project), text: unsent[tab.id]?.text ?? "", attachments: unsent[tab.id]?.attachments ?? [],
                              skills: unsent[tab.id]?.restoredSkills ?? []))
        }
        store.restore(pairs: saved.pairs ?? [])
        for front in saved.projects?.compactMap(\.front) ?? [] {
            if let tab = store.sessions.first(where: { $0.id == front }) { store.select(tab) }
        }
        if let path = saved.selectedProject {
            _ = listed(path)
        } else if let id = saved.selected, let tab = store.sessions.first(where: { $0.saved.conversation == id }) {
            store.select(tab)
        }

        // They were in sight before, so they do not seem to be lost.
        if hadTerminals { panel.shown = true }

        let restored = store.sessions
        let sideTabs = tabs.flatMap { $0.side ?? [] }.count
        let working = restored.flatMap(\.sideTabs).filter(\.works).count
        let loads = restored.map { loadConversation(of: $0) }
        let log = Task {
            for load in loads { await load.value }
            let failed = restored.filter { !$0.usable }.count
            RestoreLog.record("restored \(restored.count - failed), failed \(failed), "
                + "side panel tabs restored \(working), failed \(sideTabs - working)")
        }

        if let window, !store.blockedFiles.isEmpty {
            let alert = NSAlert()
            alert.messageText = "Gorge can't save its tabs"
            alert.informativeText = "This file is damaged and could not be renamed: \(store.blockedFiles.joined(separator: ", ")). "
                + "It stays as it is, and changes are not saved until you move it and reopen Gorge."
            alert.beginSheetModal(for: window)
        }
        return log
    }

    private struct SetupError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    @objc func toggleSidePanel() { panel.toggle(beside: store.selected) }

    /// For a new window: as large as its content at the current zoom, if the screen has the room.
    private static func rect(width: CGFloat, height: CGFloat) -> NSRect {
        let scale = max(1, Zoom.shared.scale), screen = NSScreen.main?.visibleFrame.size ?? NSSize(width: width, height: height)
        return NSRect(x: 0, y: 0, width: min(width * scale, screen.width), height: min(height * scale, screen.height - 40))
    }

    @objc func showSettings() {
        if let settingsWindow { settingsWindow.makeKeyAndOrderFront(nil); auth.refresh(usage: true); return }
        let w = NSWindow(contentRect: Self.rect(width: 920, height: 620),
                         styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        w.title = "Settings"
        w.backgroundColor = Theme.Palette.nsWindowBackground
        w.isReleasedWhenClosed = false
        w.contentView = NSHostingView(rootView: SettingsView(auth: auth, onSignIn: { [weak self] in self?.signIn($0) },
                                                      onCopilotSignOut: { [weak self] in self?.signIn(.copilot, out: true) },
                                                      onClose: { [weak self] in self?.closeSettings() }))
        w.delegate = self
        settingsWindow = w
        // A modal over the workspace, which must be in sight for it.
        if let window {
            // Quitting must not be held up by it.
            w.preventsApplicationTerminationWhenModal = false
            window.makeKeyAndOrderFront(nil)
            window.beginSheet(w)
        }
        settingsRefresh = Task { [weak self] in
            while (try? await Task.sleep(for: .seconds(60))) != nil {
                guard let self, let settingsWindow else { return }
                // Not while it is covered or minimized.
                if settingsWindow.occlusionState.contains(.visible) { auth.refresh() }
            }
        }
    }

    private func closeSettings() {
        guard let closing = settingsWindow else { return }
        settingsWindow = nil
        settingsRefresh?.cancel()
        window?.endSheet(closing)
        closing.orderOut(nil)
    }

    /// Runs the login command in its own window, one per account.
    /// Copilot has no command to sign out, so `out` opens it for `/logout`.
    private func signIn(_ agent: AgentID, out: Bool = false) {
        if let open = signIns[agent] {
            guard open.terminal.ended else { open.window.makeKeyAndOrderFront(nil); return }
            open.window.close() // It only shows why the last try failed.
        }
        let script: URL
        do { script = try SessionLauncher.stageLogin(agent, out: out) } catch {
            auth.failure = .init(title: "Could not sign \(out ? "out of" : "in to") \(agent.label)", reason: error.localizedDescription)
            return
        }
        // `-l` loads the login profile so Homebrew/npm paths are found when the
        // app was started from Finder.
        let terminal = TerminalProcess(executable: "/bin/zsh", args: ["-l", script.path], directory: NSHomeDirectory())
        let w = NSWindow(contentRect: Self.rect(width: 720, height: 440),
                         styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        w.title = out ? "Sign out of \(agent.label)" : "Sign in to \(agent.label)"
        if out { w.subtitle = "Type /logout, then close this window." }
        w.isReleasedWhenClosed = false
        w.contentView = terminal.view
        w.delegate = self
        w.center()
        signIns[agent] = (w, terminal)
        // After an error the window stays, so the message can be read.
        terminal.onExit = { [weak self, weak w] code in
            if code == 0 { w?.close() } else { self?.auth.refresh() }
        }
        w.makeKeyAndOrderFront(nil)
        w.makeFirstResponder(terminal.view)
    }

    func windowDidBecomeKey(_ notification: Notification) {
        guard notification.object as? NSWindow === window else { return }
        (windowClosed, cardsGivenUp) = (false, false)
        closeSearch() // For example after a click in Settings and back.
        closeUsage()
    }

    func windowDidResize(_ notification: Notification) {
        if let window, notification.object as? NSWindow === window {
            search?.setFrame(window.frame, display: true)
            usage?.setFrame(window.frame, display: true)
        }
    }

    /// Without a working agent, Gorge quits after its window. Codex may be
    /// done while its card is still open.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard sender === window, let cards = Self.cardText(store.sessions, "Gorge may quit, and open cards are then lost.") else { return true }
        let confirmed = Self.confirm("Close the window?", cards, action: "Close Window")
        // While an agent works, the app stays, and quitting it asks as usual.
        cardsGivenUp = confirmed && !isWorking
        return confirmed
    }

    func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? NSWindow else { return }
        if closing === window { windowClosed = true; closeSearch(); closeUsage() }
        if let agent = signIns.first(where: { $0.value.window === closing })?.key {
            signIns.removeValue(forKey: agent)?.terminal.stop()
            auth.refresh()
        }
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        let needsProject: [Selector?] = [#selector(newSession), #selector(newTerminal), #selector(removeSelectedProject)]
        if item.action == #selector(reopenTab) { return store.canReopen }
        if item.action == #selector(toggleSearch) { return window?.attachedSheet == nil && NSApp.modalWindow == nil }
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
        add("Gorge", [item("Settings…", #selector(showSettings), ","),
                          item("Quit Gorge", #selector(quit), "q")])
        add("Project", [item("Add Project…", #selector(addProject), "o"),
                        item("Remove Project…", #selector(removeSelectedProject), "")])
        add("Tab", [item("New Chat", #selector(newSession), "n"),
                    item("New Terminal", #selector(newTerminal), "t"),
                    .separator(),
                    item("Close Tab", #selector(closeTab), "w"),
                    item("Reopen Closed Tab", #selector(reopenTab), "T")])
        add("Edit", [
            NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"),
            NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "Z"),
            .separator(),
            NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"),
            NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"),
            NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"),
            NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"),
            .separator(),
            item("Search…", #selector(toggleSearch), "k"),
        ])
        let sidebar = NSMenuItem(title: "Toggle Sidebar", action: #selector(NSSplitViewController.toggleSidebar(_:)), keyEquivalent: "s")
        sidebar.keyEquivalentModifierMask = [.command, .control]
        add("View", [sidebar, item("Toggle Side Panel", #selector(toggleSidePanel), "j"), .separator()] + ZoomMenu.shared.items)
        add("Window", [NSMenuItem(title: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "W")])
        return main
    }
}
