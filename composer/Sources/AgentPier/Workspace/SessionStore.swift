import Foundation
import Observation

/// One main tab: an agent session, with the tabs beside it. It runs only in the
/// project that owns it.
@MainActor
@Observable
final class Session: Identifiable {
    let id: UUID
    let project: Project
    private let fixedAgent: AgentID?
    private let fixedPreference: LaunchPreference?
    /// Agent/model/effort choices of a session that has not started yet.
    let setup: ComposerModel?
    let chat: DeferredChat
    /// Shared with `setup`, so that it stays when the first message is sent.
    let voice: VoiceChoice
    /// Where the chat works: the project folder, or one of its worktrees. A
    /// chat that moves gets a new tab object.
    var folder: String { chat.folder }
    var place: Project { folder == project.path ? project : Project(path: folder, lastOpened: nil, isFavorite: false) }
    /// The switchers. Nil only until the tab is set up.
    @ObservationIgnored var folderActions: FolderActions?
    /// The tabs in the side panel. Their shells run on while another chat is selected.
    private(set) var sideTabs: [SideTab] = []
    private var frontSideTab: UUID?
    /// The MCP tab that was selected last, which `/mcp` returns to.
    @ObservationIgnored private var recentMcpTab: UUID?
    /// Shared by the chat's MCP tabs.
    @ObservationIgnored private(set) lazy var mcp = McpList(self)
    /// Text in the chat field.
    var chatDraft = "" {
        didSet {
            recalled = nil
            if !chatDraft.isEmpty { suggestion = nil }
        }
    }
    var chatAttachments: [Attachment] = []
    /// Chosen from the list for the message in the chat field.
    var chatSkills: [Skill] = []
    /// The earlier message that the arrow keys put in the chat field, until the
    /// text changes in any way.
    private(set) var recalled: UUID?
    /// The agent's idea for the next message, while the chat field is empty.
    /// Never saved.
    var suggestion: String?
    /// Turns that had finished when the user last left this tab.
    var seen = 0
    /// A small tab at the left end, which ⌘W leaves open.
    var pinned = false
    /// From the chat beside this one, until the user starts or discards it.
    var incoming: IncomingPrompt?

    var agent: AgentID { setup?.agent ?? fixedAgent ?? .fallback }
    /// The options can still change, so the tab goes by its account.
    var isNew: Bool { setup != nil && !locked }
    /// Nothing would be missed if another chat took its place.
    var isUnused: Bool { isNew && !pinned && !hasDraft && sideTabs.isEmpty }
    /// The first line of the first message, so sessions in one project differ.
    var title: String { (chat.name ?? chat.firstMessage?.title)?.firstLine ?? agent.label }
    /// Model and effort, as the composer names them.
    var choices: String { modelAndEffort.joined(separator: " · ") }
    var modelAndEffort: [String] {
        let model = setup?.modelChipLabel ?? fixedPreference?.model ?? chat.reported.model ?? "Default model"
        let effort = setup?.effortChipLabel ?? (fixedPreference?.effort ?? chat.reported.effort).map { EffortCopy.option($0).label } ?? "Default effort"
        return [model, effort]
    }
    /// Options can only change until the first message starts the agent.
    var locked: Bool { chat.started }

    var busy: Bool { chat.busy }
    /// Text in the composer or the chat field.
    private var typed: String { locked || setup == nil ? chatDraft : setup?.prompt ?? "" }
    private var attached: [Attachment] { locked || setup == nil ? chatAttachments : setup?.attachments ?? [] }
    var hasDraft: Bool { !Draft(text: typed, attachments: attached).isEmpty }
    /// Everything that would be lost without saving it: messages of a
    /// conversation that cannot be reopened yet, then what is typed.
    var unsent: String {
        (chat.unconfirmed.map(\.text) + [typed]).filter { !$0.allSatisfy(\.isWhitespace) }.joined(separator: "\n\n")
    }
    /// The attachments of the same messages.
    var unsentAttachments: [Attachment] {
        (chat.unconfirmed.flatMap(\.attachments) + attached).withoutRepeats
    }
    /// The skills of the same messages.
    var unsentSkills: [Skill] {
        let typed = Draft(text: typed, skills: locked || setup == nil ? chatSkills : setup?.skills ?? [])
        return Draft.joined(chat.unconfirmed + [typed]).skills
    }
    var hasUnsent: Bool { !unsent.isEmpty || !unsentAttachments.isEmpty }
    /// False when the tab came back but cannot continue as it was.
    var usable: Bool {
        place.exists && !chat.ended && chat.unavailable == nil && agent.isConfigured
    }

    func state(front: Bool) -> TabState {
        TabState(turn: chat.turn, asking: !chat.approvals.isEmpty, ended: chat.ended, front: front, seen: seen)
    }

    /// An open Codex card, which is lost with the tab. Claude counts as working
    /// while it asks; Codex may not.
    var openCard: String? {
        let cards = chat.approvals
        guard agent.provider == .codex, let card = cards.first else { return nil }
        let name = title.count > 60 ? title.prefix(60) + "…" : title[...]
        return "\(agent.label) is waiting for \(card.isQuestion ? "an answer to its question" : "your approval") in “\(name)”\(cards.count > 1 ? ", with \(cards.count - 1) more behind it" : "")."
    }

    /// Side chats are not kept, so that no question is stored.
    private var savedSideTabs: [SavedSideTab] { sideTabs.filter { $0.kind != .sideChat }.map(\.saved) }

    /// What is needed to reopen this tab, without its unsent text.
    var saved: SavedTab {
        SavedTab(id: id, project: project.path, agent: agent,
                 model: setup?.model ?? fixedPreference?.model ?? chat.reported.model,
                 effort: setup?.effort ?? fixedPreference?.effort ?? chat.reported.effort,
                 permission: (isNew ? setup?.permission : chat.permission)?.saved(for: agent.provider),
                 voice: voice.id,
                 conversation: chat.resumableID, stopped: chat.savedStop,
                 side: savedSideTabs.isEmpty ? nil : savedSideTabs, sideFront: frontSideTab,
                 pinned: pinned ? true : nil,
                 folder: folder == project.path ? nil : folder,
                 fork: chat.resumableID == nil ? chat.fork : nil,
                 forkedFrom: forkedFrom)
    }

    /// The key of the conversation this one was forked from.
    var forkedFrom: String?

    /// A tab whose conversation exists already.
    init(id: UUID, agent: AgentID, project: Project, preference: LaunchPreference, chat: DeferredChat) {
        self.id = id
        fixedAgent = agent
        self.project = project
        fixedPreference = preference
        setup = nil
        self.chat = chat
        voice = VoiceChoice()
        returnTexts()
    }

    init(id: UUID, setup: ComposerModel, project: Project, chat: DeferredChat) {
        self.id = id
        fixedAgent = nil
        self.project = project
        fixedPreference = nil
        self.setup = setup
        self.chat = chat
        voice = setup.voice
        returnTexts()
    }

    /// Messages that the agent did not take go before what is typed.
    private func returnTexts() {
        chat.holds = { [weak self] draft in
            self.flatMap { SuggestionCatalog.hold(draft, agent: $0.agent, directory: $0.folder) }
        }
        chat.onResumeFailed = { [weak self] failure in
            guard let self else { return }
            putBack([Draft(text: failure.unsent, attachments: failure.attachments, skills: failure.skills)])
            guard failure.notStarted, let setup, !locked else { return }
            // Also what was typed since.
            setup.startFailed(failure.reason, Draft(text: chatDraft, attachments: chatAttachments, skills: chatSkills))
            (chatDraft, chatAttachments, chatSkills) = ("", [], [])
        }
        chat.onReturned = { [weak self] drafts, _ in self?.putBack(drafts) }
        chat.onSuggestion = { [weak self] text in
            guard let self else { return }
            suggestion = chatDraft.isEmpty ? text : nil
        }
    }

    /// What ↑ or ↓ does in the chat field.
    enum Recall: Equatable {
        case moveCursor, stay
        case show(String)
    }

    /// Goes through the messages the user sent in this conversation.
    func recall(earlier: Bool) -> Recall {
        guard recalled != nil || chatDraft.isEmpty else { return .moveCursor }
        let messages = chat.items.filter { $0.kind == .user && !$0.isAnswer && !$0.text.isEmpty }
        // Past the newest one, unless a message shows.
        let place = recalled.map { id in messages.firstIndex { $0.id == id } } ?? messages.count
        // The message went back to the user, so the text is theirs now.
        guard let place else { recalled = nil; return .moveCursor }
        let next = earlier ? place - 1 : place + 1
        guard next >= 0, next <= messages.count else { return .stay }
        chatDraft = next == messages.count ? "" : messages[next].text
        // An earlier message is typed text: its skills must be chosen again.
        if next < messages.count { chatSkills = [] }
        recalled = next == messages.count ? nil : messages[next].id
        return .show(chatDraft)
    }

    /// Adds files and images to the message in the chat field.
    func attach(_ sources: [Attachment.Source]) {
        if let issue = Attachment.add(sources, to: &chatAttachments) { chat.explain(issue) }
    }

    private func putBack(_ drafts: [Draft]) {
        chatAttachments = (drafts.flatMap(\.attachments) + chatAttachments).withoutRepeats
        let returned = drafts.map(\.text).filter { !$0.isEmpty }.joined(separator: "\n\n")
        // The recalled text may be a copy of one of them.
        let copy = recalled != nil && "\n\n\(returned)\n\n".contains("\n\n\(chatDraft)\n\n")
        let whole = Draft.joined(drafts + (copy ? [] : [Draft(text: chatDraft, skills: chatSkills)]))
        (chatDraft, chatSkills) = (whole.text, whole.skills)
    }

    // MARK: Side panel

    /// For a changes tab, once, and again after a failure.
    func readPastEdits(_ read: (String, AgentID) async -> [AgentEdit]? = SessionHistory.edits) async {
        await chat.readPastEdits { await read($0, agent) }
    }

    var sideTab: SideTab? { sideTabs.first { $0.id == frontSideTab } }
    func select(_ tab: SideTab) {
        frontSideTab = tab.id
        if tab.kind == .mcp { recentMcpTab = tab.id }
    }
    var lastMcpTab: SideTab? {
        sideTabs.first { $0.id == recentMcpTab } ?? sideTabs.last { $0.kind == .mcp }
    }

    /// At the right end, and selected.
    func add(_ tab: SideTab) {
        sideTabs.append(tab)
        select(tab)
    }

    func close(_ tab: SideTab) {
        guard let index = sideTabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tab.stop()
        sideTabs.remove(at: index)
        if frontSideTab == tab.id { frontSideTab = (sideTabs.dropFirst(index).first ?? sideTabs.last)?.id }
    }

    func stop() {
        chat.stop()
        sideTabs.forEach { $0.stop() }
    }
}

private extension [Attachment] {
    var withoutRepeats: [Attachment] {
        var seen = Set<String>()
        return filter { seen.insert($0.path).inserted }
    }
}

@MainActor
@Observable
final class SessionStore {
    private(set) var projects: [Project] = []
    /// The tabs of all projects.
    private(set) var sessions: [Session] = []
    private(set) var selectedPath: String?
    /// The worktrees seen of each project, by project path.
    @ObservationIgnored private(set) var worktrees: [String: [String]] = [:]
    /// The folder colours the user chose, by project path.
    private(set) var colours: [String: AccountColour] = [:]
    /// Pinned chats without a tab. A chat with one has `Session.pinned` instead.
    private(set) var pins: [SavedSessions.Pin] = []
    /// Forks without an open tab; `links` has all.
    private var forks: [String: String] = [:]
    /// Tabs that show side by side, left and right.
    private(set) var pairs: [[UUID]] = []
    /// The tab in front in each project, by project path.
    private var selectedTabs: [String: UUID] = [:]
    /// Folder checks read the disk, which nothing observes; bump to check again.
    var folderChecks = 0
    /// Takes keyboard focus from the tab being left, whose view stays alive.
    @ObservationIgnored var onLeave: (() -> Void)?
    /// A chat or project was chosen, also the one already in front.
    @ObservationIgnored var onSelect: (() -> Void)?
    /// Closed tabs, newest last. Kept until the app quits.
    @ObservationIgnored private var closed: [SavedDraft] = []
    @ObservationIgnored private let sessionsFile: StateFile
    @ObservationIgnored private let draftsFile: StateFile
    /// AgentPier's own copies of images.
    @ObservationIgnored private let attachments: URL
    /// A damaged file may still name some of them, so this run deletes none.
    @ObservationIgnored private var keepsAttachments = false

    init(folder: URL = StateFile.folder) {
        sessionsFile = StateFile("sessions.json", in: folder)
        draftsFile = StateFile("drafts.json", in: folder)
        attachments = folder.appendingPathComponent("attachments")
    }

    var selectedProject: Project? { projects.first { $0.path == selectedPath } }
    var selected: Session? { selectedProject.flatMap(front) }

    /// The tab that comes to the front with the project.
    func front(in project: Project) -> Session? { sessions.first { $0.id == selectedTabs[project.path] } }

    /// The keys of the conversations that are open in a tab.
    var openConversations: Set<String> {
        Set(sessions.compactMap { tab in tab.chat.sessionID.map { PastConversation.key(tab.agent, $0) } })
    }

    /// The pinned ones first.
    func tabs(of project: Project) -> [Session] {
        let tabs = sessions.filter { $0.project.path == project.path }
        return tabs.filter(\.pinned) + tabs.filter { !$0.pinned }
    }

    func state(of session: Session) -> TabState { session.state(front: shown.contains { $0 === session }) }

    // MARK: Side by side

    /// Left and right. A pinned tab stands alone.
    func pair(of session: Session) -> [Session]? {
        guard let ids = pairs.first(where: { $0.contains(session.id) }) else { return nil }
        let both = ids.compactMap { id in sessions.first { $0.id == id && !$0.pinned } }
        return both.count == 2 ? both : nil
    }
    func partner(of session: Session) -> Session? { pair(of: session)?.first { $0 !== session } }
    func isRight(_ session: Session) -> Bool { pair(of: session)?.last === session }
    /// The chats in view.
    var shown: [Session] { selected.map { pair(of: $0) ?? [$0] } ?? [] }

    /// Puts `right` beside `left`, in place of what was beside either of them.
    func pair(_ left: Session, _ right: Session) {
        guard left !== right, left.project.path == right.project.path else { return }
        (left.pinned, right.pinned) = (false, false)
        pairs.removeAll { $0.contains(left.id) || $0.contains(right.id) }
        sessions.removeAll { $0 === right }
        let index = sessions.firstIndex { $0 === left }.map { $0 + 1 } ?? sessions.endIndex
        sessions.insert(right, at: index)
        pairs.append([left.id, right.id])
        select(right)
    }

    /// The last run's, once its tabs are added.
    func restore(pairs saved: [[UUID]]) {
        pairs = saved.filter { $0.count == 2 && $0.allSatisfy { id in sessions.contains { $0.id == id } } }
    }

    /// The most urgent state among the project's tabs, if any needs attention.
    func urgentState(of project: Project) -> TabState? {
        let tabs = tabs(of: project)
        let states = tabs.map(state)
        return TabState.urgent.first(where: states.contains) ?? (tabs.contains { $0.chat.stopped != nil } ? .stopped : nil)
    }

    /// Nil for the plain folder.
    func colour(_ project: Project, _ colour: AccountColour?) { colours[project.path] = colour }

    func isMissing(_ project: Project) -> Bool {
        _ = folderChecks
        return !project.exists
    }

    // MARK: Saving

    private var snapshot: SavedSessions {
        let saved = projects.flatMap(tabs).map(\.saved)
        _ = folderChecks
        var accounts: [AccountConfig] = []
        for agent in saved.compactMap(\.agent) where agent.isKnown && !accounts.contains(where: { $0.id == agent.id }) {
            accounts.append(agent.config)
        }
        return SavedSessions(
            selected: selected?.saved.conversation,
            sessions: saved.compactMap { tab in
                guard let id = tab.conversation, let agent = tab.agent else { return nil }
                return .init(id: id, agent: agent, project: tab.project, model: tab.model, effort: tab.effort)
            },
            projects: projects.map { .init(path: $0.path, front: selectedTabs[$0.path], worktrees: worktrees[$0.path],
                                   colour: colours[$0.path]?.rawValue) },
            selectedProject: selectedPath, tabs: saved, accounts: accounts, pins: pins.isEmpty ? nil : pins,
            forks: links.isEmpty ? nil : links,
            pairs: pairs.isEmpty ? nil : pairs)
    }

    private func saveDrafts() {
        let used = sessions.flatMap(\.unsentAttachments)
        draftsFile.save(sessions.filter(\.hasUnsent).map { SavedDraft(tab: $0.saved, text: $0.unsent, attachments: $0.unsentAttachments, skills: $0.unsentSkills) })
        // Only once the file no longer names them.
        guard !draftsFile.failed, !keepsAttachments else { return }
        Attachment.sweep(attachments, keeping: used + closed.flatMap { $0.attachments ?? [] })
    }

    /// Closed tabs do not come back after this.
    func saveForQuit() {
        closed = []
        save()
    }

    /// The tabs first: a crash in between then repeats a sent message as unsent
    /// text instead of losing it.
    func save() {
        sessionsFile.save(snapshot)
        saveDrafts()
    }

    /// Saves now and from then on: tabs at once, text within a second of a change.
    func keepSaved() {
        keepTabsSaved()
        keepDraftsSaved()
        // After a crash, the chat shows the last saved time.
        Task { [weak self] in
            while true {
                try? await Task.sleep(for: .seconds(60))
                guard let self else { return }
                if sessions.contains(where: \.busy) { sessionsFile.save(snapshot) }
            }
        }
    }

    private func keepTabsSaved() {
        withObservationTracking { sessionsFile.save(snapshot) } onChange: { [weak self] in
            Task { @MainActor in self?.keepTabsSaved() }
        }
    }

    private func keepDraftsSaved() {
        withObservationTracking { saveDrafts() } onChange: { [weak self] in
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(800))
                self?.keepDraftsSaved()
            }
        }
    }

    /// What the last run saved. Damaged files are renamed; `aside` has their
    /// new names. Unsent text goes with damaged tabs, because it belongs to them.
    func load() -> (saved: SavedSessions, drafts: [SavedDraft], aside: [String]) {
        let loaded = read()
        keepsAttachments = !loaded.aside.isEmpty || !blockedFiles.isEmpty
        return loaded
    }

    private func read() -> (saved: SavedSessions, drafts: [SavedDraft], aside: [String]) {
        do {
            let saved: SavedSessions = try sessionsFile.load() ?? SavedSessions()
            do { return (saved, try draftsFile.load() ?? [], []) }
            catch { return (saved, [], [draftsFile.setAside()].compactMap { $0 }) }
        } catch {
            return (SavedSessions(), [], [sessionsFile.setAside(), draftsFile.setAside()].compactMap { $0 })
        }
    }

    /// Tabs whose unsent text did not reach the disk.
    var unsavedDrafts: Int {
        sessionsFile.failed || draftsFile.failed ? sessions.filter(\.hasUnsent).count : 0
    }

    /// Damaged files that could not be renamed; they are left as they are.
    var blockedFiles: [String] { [sessionsFile, draftsFile].filter(\.blocked).map(\.url.path) }

    // MARK: Pins

    /// The pinned chats of a project, newest first. `listed`: its past
    /// conversations. A closed one that is not among them does not show.
    func pinned(in project: Project, listed: [PastConversation]) -> [PastConversation] {
        let known = Dictionary(listed.map { ($0.key, $0) }) { $1 }
        let open: [PastConversation] = tabs(of: project).compactMap { tab in
            guard tab.pinned, let id = tab.chat.sessionID else { return nil }
            // A chat that just started is not listed yet.
            return known[PastConversation.key(tab.agent, id)]
                ?? PastConversation(id: id, agent: tab.agent, title: tab.title, last: Date())
        }
        let closed = pins.filter { $0.project == project.path }.compactMap { known[PastConversation.key($0.agent, $0.id)] }
        return (open + closed).sorted(by: PastConversation.isNewer)
    }

    func isPinned(_ conversation: PastConversation) -> Bool {
        tab(of: conversation)?.pinned ?? pins.contains { $0.agent == conversation.agent && $0.id == conversation.id }
    }

    /// From a list of past conversations, with a tab or without.
    func pin(_ conversation: PastConversation, in project: Project, _ pinned: Bool) {
        if let tab = tab(of: conversation) { tab.pinned = pinned; return }
        pins.removeAll { $0.agent == conversation.agent && $0.id == conversation.id }
        if pinned { pins.append(.init(id: conversation.id, agent: conversation.agent, project: project.path)) }
    }

    /// Each fork's conversation key, to its original's.
    var links: [String: String] {
        sessions.reduce(into: forks) { links, tab in
            if let from = tab.forkedFrom, let id = tab.chat.sessionID { links[PastConversation.key(tab.agent, id)] = from }
        }
    }

    /// A fork that has no conversation yet goes by its tab's id.
    func tab(of conversation: PastConversation) -> Session? {
        sessions.first { $0.agent == conversation.agent && ($0.chat.sessionID == conversation.id || $0.id.uuidString == conversation.id) }
    }

    /// Keeps those seen earlier, which may be removed by now.
    func remember(worktrees found: [String], of path: String) {
        let known = worktrees[path] ?? []
        let new = found.filter { $0 != path && !known.contains($0) }
        guard !new.isEmpty else { return }
        worktrees[path] = known + new
        folderChecks += 1 // Saved with the tabs.
    }

    /// The last run's, before its tabs are added.
    func restore(pins: [SavedSessions.Pin], forks: [String: String] = [:]) { (self.pins, self.forks) = (pins, forks) }

    /// A tab that takes a pinned chat takes its pin.
    private func takePin(_ session: Session) {
        guard let id = session.chat.sessionID,
              let index = pins.firstIndex(where: { $0.agent == session.agent && $0.id == id }) else { return }
        pins.remove(at: index)
        session.pinned = true
    }

    // MARK: Changes

    /// Every change of the tab in front goes through here.
    private func change(_ body: () -> Void) {
        let old = selected
        for tab in shown { tab.seen = tab.chat.turn.finished }
        body()
        guard let new = selected else { onLeave?(); return }
        guard new.id != old?.id else { return }
        onLeave?()
        new.setup?.promptFocusToken += 1
    }

    /// Selects the project, adding it first if its folder is not listed.
    /// Returns the listed one: a restored path may contain a symbolic link.
    @discardableResult
    func open(_ project: Project) -> Project {
        let folder = Project.normalizedPath(project.url)
        let listed = projects.first { $0.path == project.path || Project.normalizedPath($0.url) == folder }
        change {
            if listed == nil { projects.append(project) }
            selectedPath = (listed ?? project).path
        }
        return listed ?? project
    }

    func select(path: String) {
        change { selectedPath = path }
        onSelect?()
    }

    func select(_ session: Session) {
        change {
            selectedPath = session.project.path
            selectedTabs[session.project.path] = session.id
        }
        onSelect?()
    }

    /// Adds a tab to its project, which must be listed, and selects it.
    func add(_ session: Session) {
        takePin(session)
        sessions.append(session)
        select(session)
    }

    /// Puts a tab in the place of an unused one, which is then gone.
    func replace(_ old: Session, with session: Session) {
        guard let index = sessions.firstIndex(where: { $0.id == old.id }) else { return add(session) }
        old.stop()
        takePin(session)
        pairs = pairs.map { $0.map { $0 == old.id ? session.id : $0 } }
        sessions[index] = session
        select(session)
    }

    func close(_ session: Session) {
        let path = session.project.path
        let tabs = tabs(of: session.project)
        guard let index = tabs.firstIndex(where: { $0.id == session.id }) else { return }
        forks = links
        var tab = session.saved
        // The user ended this turn, not the app.
        if session.busy { tab.stopped = nil }
        // A pinned chat stays in the project's list, which then holds the pin.
        if session.pinned, let id = session.chat.resumableID {
            pins.append(.init(id: id, agent: session.agent, project: path))
            tab.pinned = nil
        }
        closed.append(SavedDraft(tab: tab, text: session.unsent, attachments: session.unsentAttachments, skills: session.unsentSkills))
        session.stop()
        let partner = partner(of: session)
        change {
            sessions.removeAll { $0.id == session.id }
            pairs.removeAll { $0.contains(session.id) }
            if selectedTabs[path] == session.id {
                selectedTabs[path] = partner?.id ?? (tabs.dropFirst(index + 1).first ?? tabs.prefix(index).last)?.id
            }
        }
    }

    /// Texts that removing the project deletes, those of its closed tabs too.
    func draftCount(in project: Project) -> Int {
        tabs(of: project).filter(\.hasUnsent).count
            + closed.filter { $0.tab.project == project.path && !($0.text.isEmpty && $0.attachments == nil) }.count
    }

    var canReopen: Bool { !closed.isEmpty }
    func takeLastClosed() -> SavedDraft? { closed.popLast() }
    func takeClosed(_ past: PastConversation) -> SavedDraft? {
        closed.lastIndex { $0.tab.conversation == past.id && $0.tab.agent == past.agent }.map { closed.remove(at: $0) }
    }

    /// Ends the project's tabs. Nothing in its folder is touched.
    func remove(_ project: Project) {
        guard let index = projects.firstIndex(where: { $0.path == project.path }) else { return }
        tabs(of: project).forEach { $0.stop() }
        closed.removeAll { $0.tab.project == project.path }
        pins.removeAll { $0.project == project.path }
        pairs.removeAll { ids in tabs(of: project).contains { ids.contains($0.id) } }
        change {
            sessions.removeAll { $0.project.path == project.path }
            selectedTabs[project.path] = nil
            worktrees[project.path] = nil
            colours[project.path] = nil
            projects.remove(at: index)
            if selectedPath == project.path {
                selectedPath = projects.isEmpty ? nil : projects[min(index, projects.count - 1)].path
            }
        }
    }
}

/// A chat whose agent process starts with the first message: the options can
/// still change until then, and a restored session costs nothing until used.
@MainActor
@Observable
final class DeferredChat: AgentChat {
    private var inner: (any AgentChat)?
    /// Why the last message was not sent. Shown last, until one is accepted.
    private var refusal: ChatItem?
    private(set) var firstMessage: Draft?
    /// Restored sessions only: the agent's name for the conversation.
    private(set) var name: String?
    private let savedID: String?
    /// Why this session must not run, if so.
    let unavailable: String?
    /// Messages sent while the conversation could not be reopened yet.
    private var sent: [Draft] = []
    private var history: [ChatItem] = []
    /// What the reopened conversation last ran with, if its agent told.
    private(set) var reported = LaunchPreference()
    private var loading = false
    /// The edits from before the tab was opened. Only a changes tab needs them,
    /// and it shows more of them than the chat has messages.
    enum PastEdits {
        case none, unread, reading, failed
        case read([AgentEdit])
    }
    private(set) var pastEdits = PastEdits.none
    /// All that changes while the agent works, if the project is in a git repository.
    let snapshots: ChatSnapshots
    /// Why the conversation cannot continue; offers a new chat.
    private var gone: ChatItem?
    /// When the app closed while the agent worked, until a message is accepted.
    private(set) var stopped: Date?
    /// Restored sessions only: the mode to continue with.
    private var nextPermission: PermissionMode?
    /// The last `stopped`, in case the conversation does not take the message.
    private var stoppedBefore: Date?
    private static let readyNote = ChatItem(
        kind: .info, text: "This conversation is ready to continue. Nothing runs until you send a message.")
    private let agentName: String
    @ObservationIgnored var onResumeFailed: ((ResumeFailure) -> Void)?
    @ObservationIgnored var onReturned: ((_ drafts: [Draft], _ accepted: Bool) -> Void)?
    @ObservationIgnored var onSuggestion: ((String?) -> Void)?
    @ObservationIgnored var onOpenChat: ((String) async -> String?)?
    @ObservationIgnored var onSendToOther: ((String) -> String?)?
    @ObservationIgnored var onBrowser: ((AgentBrowser.Action) async -> AgentBrowser.Answer)?
    @ObservationIgnored var browserElement: ((Int) -> String?)?
    /// Why a message must stay in the message box.
    @ObservationIgnored var holds: ((Draft) -> String?)?
    private let project: Project
    @ObservationIgnored private let make: (Draft) throws -> any AgentChat

    init(project: Project, unavailable: String? = nil, make: @escaping (Draft) throws -> any AgentChat) {
        self.project = project
        self.make = make
        savedID = nil
        self.unavailable = unavailable
        agentName = ""
        snapshots = ChatSnapshots(project: project.path)
        followTurns()
    }

    private func followTurns() {
        snapshots.follow(conversation: { [weak self] in self?.sessionID }) { [weak self] in self?.inner?.turn.busy ?? false }
    }

    /// Where a fork starts. Its messages show before the agent has made its copy.
    @ObservationIgnored private(set) var fork: ForkPoint?

    /// A fork of another conversation. `make` must fork `fork.source`.
    convenience init(forking fork: ForkPoint, agent: AgentID, project: Project, unavailable: String? = nil,
                     permission: PermissionMode? = nil, make: @escaping (Draft) throws -> any AgentChat) {
        self.init(project: project, unavailable: unavailable, make: make)
        self.fork = fork
        nextPermission = permission
        name = "Loading…"
        loading = true
    }

    /// A session from before a restart. `make` must resume `id`.
    init(restoring id: String, agent: AgentID, project: Project, stopped: Date? = nil, unavailable: String? = nil,
         permission: PermissionMode? = nil,
         make: @escaping (Draft) throws -> any AgentChat) {
        self.project = project
        self.make = make
        savedID = id
        self.unavailable = unavailable
        self.stopped = stopped
        nextPermission = permission
        agentName = agent.provider.name
        name = "Loading…"
        loading = true
        pastEdits = .unread
        snapshots = ChatSnapshots(project: project.path, restoring: id)
        followTurns()
    }

    func restored(_ loaded: SessionHistory.Loaded) {
        loading = false
        name = loaded.name ?? "Earlier session"
        history = loaded.items
        reported = loaded.choice
        defer {
            if let stopped {
                let today = Calendar.current.isDateInToday(stopped)
                let time = stopped.formatted(date: today ? .omitted : .abbreviated, time: .shortened)
                history.append(ChatItem(kind: .stopped, text: "AgentPier closed while \(agentName) was working, \(time)"))
            }
        }
        if let unavailable {
            // Without its account, the conversation may only seem to be gone.
            if loaded.missing || loaded.unreadable { note("Earlier messages can't be shown.") }
            refuse(unavailable)
            return
        }
        if loaded.unreadable { note("Earlier messages can't be shown. You can still continue this conversation.") }
        if !project.exists {
            // A new chat would fail too, so the folder comes first.
            if loaded.missing { note("Earlier messages can't be shown.") }
            refuse(missingText)
        } else if loaded.missing {
            gone = ChatItem(kind: .gone, text: "This conversation is no longer available.")
        }
    }

    private func note(_ text: String) { history.append(ChatItem(kind: .notice, text: text)) }
    /// Why something cannot be attached. Shown like a refused message.
    func explain(_ issue: String) { refuse(issue) }
    private func refuse(_ text: String) { refusal = ChatItem(kind: .notice, text: text) }

    /// Where the agent runs.
    var folder: String { project.path }
    /// Set for a chat in a worktree, whose folder is not the project's.
    @ObservationIgnored var inWorktree = false
    private var missingText: String {
        inWorktree ? "This chat's worktree no longer exists. You can read the chat, but not continue it." : project.missingText
    }
    var sessionID: String? { inner?.sessionID ?? savedID }
    var answered: Bool { savedID != nil || inner?.answered ?? false }
    /// Set once a restart can continue the conversation.
    var resumableID: String? { answered ? sessionID : nil }
    var unconfirmed: [Draft] { resumableID == nil ? sent : undelivered }
    var undelivered: [Draft] { inner?.undelivered ?? [] }

    var started: Bool { inner != nil }
    /// Nil also for a chat whose agent has not started or has ended.
    var runningClaude: ClaudeChat? { (inner as? ClaudeChat).flatMap { $0.running ? $0 : nil } }
    var items: [ChatItem] {
        let ready = stopped != nil && !loading && !ended && unavailable == nil && project.exists
        return history + (inner?.items ?? []) + (ready ? [Self.readyNote] : []) + [gone, refusal].compactMap { $0 }
    }
    /// The records may already have some of the new ones.
    var edits: [AgentEdit] {
        let new = inner?.edits ?? []
        guard case .read(let past) = pastEdits else { return new }
        let known = Set(past.map(\.id))
        return past + new.filter { !known.contains($0.id) }
    }
    /// The edited files with their diffs, for a changes tab.
    var changedFiles: [ChangedFile] {
        var past: [AgentEdit] = []
        if !snapshots.complete, case .read(let read) = pastEdits { past = read }
        return ChangedFile.list(edits, and: snapshots.files, past: past, in: project.path)
    }
    func readPastEdits(_ read: (String) async -> [AgentEdit]?) async {
        guard let savedID else { return }
        switch pastEdits {
        case .none, .reading, .read: return
        case .unread, .failed: pastEdits = .reading
        }
        pastEdits = await read(savedID).map(PastEdits.read) ?? .failed
    }
    var approvals: [ApprovalRequest] { inner?.approvals ?? [] }
    var contextUsed: Int? { inner?.contextUsed }
    /// The running agent, to ask about its MCP servers.
    var mcpLine: McpLine? { inner as? McpLine }
    var turn: TurnState {
        if let inner { return inner.turn }
        var turn = TurnState()
        turn.stopped = stopped != nil
        return turn
    }
    var ended: Bool { gone != nil || inner?.ended ?? false }
    /// The time to show if the app closed now. A conversation that cannot be
    /// reopened comes back as unsent text instead.
    var savedStop: Date? { busy && resumableID != nil ? Date() : stopped }

    /// Starts the agent with the first message; throws if it cannot start.
    func start(_ draft: Draft) throws {
        if let problem = draft.problem { throw Attachment.Issue(text: problem) }
        // It must not run anywhere else.
        if inWorktree, !project.exists { throw Attachment.Issue(text: missingText) }
        let chat = try make(draft)
        chat.onResumeFailed = { [weak self] in self?.resumeFailed($0) }
        chat.onReturned = { [weak self] in self?.returned($0, accepted: $1) }
        chat.onSuggestion = { [weak self] in self?.onSuggestion?($0) }
        chat.onOpenChat = { [weak self] message in
            guard let open = self?.onOpenChat else { return OpenChat.unavailable }
            return await open(message)
        }
        chat.onSendToOther = { [weak self] message in
            guard let send = self?.onSendToOther else { return SendToOther.unavailable }
            return send(message)
        }
        chat.onBrowser = { [weak self] action in
            guard let use = self?.onBrowser else { return AgentBrowser.unavailable }
            return await use(action)
        }
        chat.browserElement = { [weak self] in self?.browserElement?($0) }
        inner = chat
        firstMessage = draft
        if resumableID == nil { sent.append(draft) }
        DaysLog.record()
    }

    func send(_ draft: Draft) -> Bool {
        guard !loading, !ended, !draft.isEmpty else { return false }
        if let unavailable { refuse(unavailable); return false }
        guard project.exists else { refuse(missingText); return false }
        if let why = holds?(draft) { refuse(why); return false }
        if let inner {
            if let problem = draft.problem { refuse(problem); return false }
            guard inner.send(draft) else { return false }
            if resumableID == nil { sent.append(draft) }
            DaysLog.record()
        } else {
            do { try start(draft) } catch { refuse(error.localizedDescription); return false }
        }
        refusal = nil
        // A second message can come before the first one fails.
        stoppedBefore = stopped ?? stoppedBefore
        stopped = nil
        return true
    }

    private func resumeFailed(_ failure: ResumeFailure) {
        if !failure.acceptedBefore { stopped = stoppedBefore }
        if failure.notStarted {
            (inner, firstMessage, sent) = (nil, nil, [])
            refuse(failure.reason)
            refusal?.failedStart = true
            refusal?.notSent = true
        } else {
            gone = ChatItem(kind: .gone, text: failure.reason)
        }
        onResumeFailed?(failure)
    }

    private func returned(_ drafts: [Draft], accepted: Bool) {
        if !accepted { stopped = stoppedBefore }
        func same(_ a: Draft, _ b: Draft) -> Bool {
            a.attachments == b.attachments && a.text.trimmingCharacters(in: .whitespacesAndNewlines) == b.text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        for draft in drafts {
            if let index = sent.lastIndex(where: { same($0, draft) }) { sent.remove(at: index) }
        }
        onReturned?(drafts, accepted)
    }

    var permission: PermissionMode? { inner?.permission ?? nextPermission }
    func setPermission(_ mode: PermissionMode) {
        if let inner { inner.setPermission(mode) } else { nextPermission = mode }
    }
    /// Codex's answer, unless the user has picked a level or the chat runs.
    func accountPermission(_ mode: PermissionMode) {
        if nextPermission == .account { nextPermission = mode }
    }

    func interrupt() { inner?.interrupt() }
    func stop() { inner?.stop() }

    /// How long a card must have been on screen, unchanged, before it can be allowed.
    private static let allowPause: Duration = .seconds(1)
    @ObservationIgnored private var shown: (card: String, since: ContinuousClock.Instant)?

    /// The view calls this once a card, or its new content, is on screen. Nil:
    /// what was there may be covered or gone.
    func cardShown(_ request: ApprovalRequest?, at time: ContinuousClock.Instant = .now) {
        shown = request.map { ($0.shownID, time) }
    }

    /// Does nothing for an approval that could not be read yet.
    func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {
        if !request.isQuestion {
            guard let shown, shown.card == request.shownID, shown.since.duration(to: .now) >= Self.allowPause else { return }
        }
        inner?.allow(request, always: always, answers: answers)
    }
    func deny(_ request: ApprovalRequest) { inner?.deny(request) }
}
