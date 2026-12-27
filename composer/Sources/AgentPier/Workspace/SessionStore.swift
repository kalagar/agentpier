import Foundation
import Observation

/// One tab: an agent session, or a terminal when `chat` is nil. It runs only in
/// the project that owns it.
@MainActor
@Observable
final class Session: Identifiable {
    let id: UUID
    let project: Project
    private let fixedAgent: AgentID?
    private let fixedPreference: LaunchPreference?
    /// Agent/model/effort choices of a session that has not started yet.
    let setup: ComposerModel?
    let chat: DeferredChat?
    /// Terminal tabs only; nil while the project folder is missing.
    private(set) var shell: TerminalProcess?
    /// Text in the chat field.
    var chatDraft = "" {
        didSet {
            recalled = nil
            if !chatDraft.isEmpty { suggestion = nil }
        }
    }
    /// The earlier message that the arrow keys put in the chat field, until the
    /// text changes in any way.
    private(set) var recalled: UUID?
    /// The agent's idea for the next message, while the chat field is empty.
    /// Never saved.
    var suggestion: String?
    /// Turns that had finished when the user last left this tab.
    var seen = 0

    var isTerminal: Bool { chat == nil }
    var agent: AgentID { setup?.agent ?? fixedAgent ?? .fallback }
    /// The options can still change, so the tab goes by its account.
    var isNew: Bool { setup != nil && !locked }
    /// The first line of the first message, so sessions in one project differ.
    var title: String {
        guard let chat else { return "Terminal" }
        return (chat.name ?? chat.firstMessage)?.firstLine ?? agent.label
    }
    /// Model and effort, as the composer names them.
    var choices: String {
        let model = setup?.modelChipLabel ?? fixedPreference?.model ?? "Default model"
        let effort = setup?.effortChipLabel ?? fixedPreference?.effort.map { EffortCopy.option($0).label } ?? "Default effort"
        return "\(model) · \(effort)"
    }
    /// Options can only change until the first message starts the agent.
    var locked: Bool { chat?.started ?? true }

    var busy: Bool { chat?.busy ?? false }
    /// Text in the composer or the chat field.
    private var typed: String { locked || setup == nil ? chatDraft : setup?.prompt ?? "" }
    var hasDraft: Bool { !typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    /// Everything that would be lost without saving it: messages of a
    /// conversation that cannot be reopened yet, then what is typed.
    var unsent: String {
        ((chat?.unconfirmed ?? []) + (hasDraft ? [typed] : [])).joined(separator: "\n\n")
    }
    /// False when the tab came back but cannot continue as it was.
    var usable: Bool {
        project.exists && (chat.map { !$0.ended && $0.unavailable == nil && (agent.isConfigured || agent.isPreview) } ?? true)
    }

    func state(front: Bool) -> TabState {
        TabState(turn: chat?.turn ?? TurnState(), asking: !(chat?.approvals.isEmpty ?? true),
                 ended: chat?.ended ?? false, front: front, seen: seen)
    }

    /// An open Codex card, which is lost with the tab. Claude counts as working
    /// while it asks; Codex may not.
    var openCard: String? {
        guard agent.provider == .codex, let cards = chat?.approvals, let card = cards.first else { return nil }
        let name = title.count > 60 ? title.prefix(60) + "…" : title[...]
        return "\(agent.label) is waiting for \(card.isQuestion ? "an answer to its question" : "your approval") in “\(name)”\(cards.count > 1 ? ", with \(cards.count - 1) more behind it" : "")."
    }

    /// What is needed to reopen this tab, without its unsent text.
    var saved: SavedTab {
        SavedTab(id: id, project: project.path, agent: isTerminal ? nil : agent,
                 model: setup?.model ?? fixedPreference?.model,
                 effort: setup?.effort ?? fixedPreference?.effort,
                 conversation: chat?.resumableID, stopped: chat?.savedStop)
    }

    /// A tab whose conversation exists already.
    init(id: UUID, agent: AgentID, project: Project, preference: LaunchPreference, chat: DeferredChat) {
        self.id = id
        fixedAgent = agent
        self.project = project
        fixedPreference = preference
        setup = nil
        self.chat = chat
        returnTexts()
    }

    init(id: UUID, setup: ComposerModel, project: Project, chat: DeferredChat) {
        self.id = id
        fixedAgent = nil
        self.project = project
        fixedPreference = nil
        self.setup = setup
        self.chat = chat
        returnTexts()
    }

    /// Messages that the agent did not take go before what is typed.
    private func returnTexts() {
        chat?.onResumeFailed = { [weak self] failure in
            self?.putBack([failure.unsent])
        }
        chat?.onReturned = { [weak self] texts, _ in self?.putBack(texts) }
        chat?.onSuggestion = { [weak self] text in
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
        let messages = (chat?.items ?? []).filter { $0.kind == .user && !$0.isAnswer }
        // Past the newest one, unless a message shows.
        let place = recalled.map { id in messages.firstIndex { $0.id == id } } ?? messages.count
        // The message went back to the user, so the text is theirs now.
        guard let place else { recalled = nil; return .moveCursor }
        let next = earlier ? place - 1 : place + 1
        guard next >= 0, next <= messages.count else { return .stay }
        chatDraft = next == messages.count ? "" : messages[next].text
        recalled = next == messages.count ? nil : messages[next].id
        return .show(chatDraft)
    }

    private func putBack(_ texts: [String]) {
        let returned = texts.filter { !$0.isEmpty }.joined(separator: "\n\n")
        // The recalled text may be a copy of one of them.
        let copy = recalled != nil && "\n\n\(returned)\n\n".contains("\n\n\(chatDraft)\n\n")
        chatDraft = [returned, copy ? "" : chatDraft].filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    init(id: UUID = UUID(), terminalIn project: Project) {
        self.id = id
        fixedAgent = nil
        self.project = project
        fixedPreference = nil
        setup = nil
        chat = nil
        openShell()
    }

    func openShell() { if shell == nil { shell = TerminalProcess.shell(in: project) } }

    func stop() {
        chat?.stop()
        shell?.stop()
    }
}

@MainActor
@Observable
final class SessionStore {
    private(set) var projects: [Project] = []
    /// The tabs of all projects.
    private(set) var sessions: [Session] = []
    private(set) var selectedPath: String?
    /// The tab in front in each project, by project path.
    private var selectedTabs: [String: UUID] = [:]
    /// Folder checks read the disk, which nothing observes; bump to check again.
    var folderChecks = 0
    /// Takes keyboard focus from the tab being left, whose view stays alive.
    @ObservationIgnored var onLeave: (() -> Void)?
    /// Closed tabs, newest last. Kept until the app quits.
    @ObservationIgnored private var closed: [SavedDraft] = []
    @ObservationIgnored private let sessionsFile: StateFile
    @ObservationIgnored private let draftsFile: StateFile

    init(folder: URL = StateFile.folder) {
        sessionsFile = StateFile("sessions.json", in: folder)
        draftsFile = StateFile("drafts.json", in: folder)
    }

    var selectedProject: Project? { projects.first { $0.path == selectedPath } }
    var selected: Session? { selectedProject.flatMap(front) }

    /// The tab that comes to the front with the project.
    func front(in project: Project) -> Session? { sessions.first { $0.id == selectedTabs[project.path] } }

    /// The keys of the conversations that are open in a tab.
    var openConversations: Set<String> {
        Set(sessions.compactMap { tab in tab.chat?.sessionID.map { PastConversation.key(tab.agent, $0) } })
    }

    func tabs(of project: Project) -> [Session] { sessions.filter { $0.project.path == project.path } }

    func state(of session: Session) -> TabState { session.state(front: session.id == selected?.id) }

    /// The most urgent state among the project's tabs, if any needs attention.
    func urgentState(of project: Project) -> TabState? {
        let tabs = tabs(of: project)
        let states = tabs.map(state)
        return TabState.urgent.first(where: states.contains) ?? (tabs.contains { $0.chat?.stopped != nil } ? .stopped : nil)
    }

    func isMissing(_ project: Project) -> Bool {
        _ = folderChecks
        return !project.exists
    }

    // MARK: Saving

    private var snapshot: SavedSessions {
        let saved = projects.flatMap(tabs).map(\.saved)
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
            projects: projects.map { .init(path: $0.path, front: selectedTabs[$0.path]) },
            selectedProject: selectedPath, tabs: saved, accounts: accounts)
    }

    private func saveDrafts() {
        draftsFile.save(sessions.filter { !$0.unsent.isEmpty }.map { SavedDraft(tab: $0.saved, text: $0.unsent) })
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
        sessionsFile.failed || draftsFile.failed ? sessions.filter { !$0.unsent.isEmpty }.count : 0
    }

    /// Damaged files that could not be renamed; they are left as they are.
    var blockedFiles: [String] { [sessionsFile, draftsFile].filter(\.blocked).map(\.url.path) }

    // MARK: Changes

    /// Every change of the tab in front goes through here.
    private func change(_ body: () -> Void) {
        let old = selected
        old?.seen = old?.chat?.turn.finished ?? 0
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

    func select(path: String) { change { selectedPath = path } }

    func select(_ session: Session) {
        change {
            selectedPath = session.project.path
            selectedTabs[session.project.path] = session.id
        }
    }

    /// Adds a tab to its project, which must be listed, and selects it.
    func add(_ session: Session) {
        sessions.append(session)
        select(session)
    }

    /// Puts a tab in the place of an unused one, which is then gone.
    func replace(_ old: Session, with session: Session) {
        guard let index = sessions.firstIndex(where: { $0.id == old.id }) else { return add(session) }
        old.stop()
        sessions[index] = session
        select(session)
    }

    func close(_ session: Session) {
        let path = session.project.path
        let tabs = tabs(of: session.project)
        guard let index = tabs.firstIndex(where: { $0.id == session.id }) else { return }
        var tab = session.saved
        // The user ended this turn, not the app.
        if session.busy { tab.stopped = nil }
        closed.append(SavedDraft(tab: tab, text: session.unsent))
        session.stop()
        change {
            sessions.removeAll { $0.id == session.id }
            if selectedTabs[path] == session.id {
                selectedTabs[path] = (tabs.dropFirst(index + 1).first ?? tabs.prefix(index).last)?.id
            }
        }
    }

    /// Texts that removing the project deletes, those of its closed tabs too.
    func draftCount(in project: Project) -> Int {
        (tabs(of: project).map(\.unsent) + closed.filter { $0.tab.project == project.path }.map(\.text))
            .filter { !$0.isEmpty }.count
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
        change {
            sessions.removeAll { $0.project.path == project.path }
            selectedTabs[project.path] = nil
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
    private(set) var firstMessage: String?
    /// Restored sessions only: the agent's name for the conversation.
    private(set) var name: String?
    private let savedID: String?
    /// Why this session must not run, if so.
    let unavailable: String?
    /// Messages sent while the conversation could not be reopened yet.
    private var sent: [String] = []
    private var history: [ChatItem] = []
    private var loading = false
    /// Why the conversation cannot continue; offers a new chat.
    private var gone: ChatItem?
    /// When the app closed while the agent worked, until a message is accepted.
    private(set) var stopped: Date?
    /// The last `stopped`, in case the conversation does not take the message.
    private var stoppedBefore: Date?
    private static let readyNote = ChatItem(
        kind: .info, text: "This conversation is ready to continue. Nothing runs until you send a message.")
    private let agentName: String
    @ObservationIgnored var onResumeFailed: ((ResumeFailure) -> Void)?
    @ObservationIgnored var onReturned: ((_ texts: [String], _ accepted: Bool) -> Void)?
    @ObservationIgnored var onSuggestion: ((String?) -> Void)?
    private let project: Project
    @ObservationIgnored private let make: (String) throws -> any AgentChat

    init(project: Project, unavailable: String? = nil, make: @escaping (String) throws -> any AgentChat) {
        self.project = project
        self.make = make
        savedID = nil
        self.unavailable = unavailable
        agentName = ""
    }

    /// A session from before a restart. `make` must resume `id`.
    init(restoring id: String, agent: AgentID, project: Project, stopped: Date? = nil, unavailable: String? = nil,
         make: @escaping (String) throws -> any AgentChat) {
        self.project = project
        self.make = make
        savedID = id
        self.unavailable = unavailable
        self.stopped = stopped
        agentName = agent.provider == .claude ? "Claude" : "Codex"
        name = "Loading…"
        loading = true
    }

    func restored(_ loaded: SessionHistory.Loaded) {
        loading = false
        name = loaded.name ?? "Earlier session"
        history = loaded.items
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
            refuse(project.missingText)
        } else if loaded.missing {
            gone = ChatItem(kind: .gone, text: "This conversation is no longer available.")
        }
    }

    private func note(_ text: String) { history.append(ChatItem(kind: .notice, text: text)) }
    private func refuse(_ text: String) { refusal = ChatItem(kind: .notice, text: text) }

    var sessionID: String? { inner?.sessionID ?? savedID }
    var answered: Bool { savedID != nil || inner?.answered ?? false }
    /// Set once a restart can continue the conversation.
    var resumableID: String? { answered ? sessionID : nil }
    var unconfirmed: [String] { resumableID == nil ? sent : undelivered }
    var undelivered: [String] { inner?.undelivered ?? [] }

    var started: Bool { inner != nil }
    var items: [ChatItem] {
        let ready = stopped != nil && !loading && !ended && unavailable == nil && project.exists
        return history + (inner?.items ?? []) + (ready ? [Self.readyNote] : []) + [gone, refusal].compactMap { $0 }
    }
    var approvals: [ApprovalRequest] { inner?.approvals ?? [] }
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
    func start(_ text: String) throws {
        let chat = try make(text)
        chat.onResumeFailed = { [weak self] in self?.resumeFailed($0) }
        chat.onReturned = { [weak self] in self?.returned($0, accepted: $1) }
        chat.onSuggestion = { [weak self] in self?.onSuggestion?($0) }
        inner = chat
        firstMessage = text
        if resumableID == nil { sent.append(text) }
        DaysLog.record()
    }

    func send(_ text: String) -> Bool {
        guard !loading, !ended, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        if let unavailable { refuse(unavailable); return false }
        guard project.exists else { refuse(project.missingText); return false }
        if let inner {
            guard inner.send(text) else { return false }
            if resumableID == nil { sent.append(text) }
            DaysLog.record()
        } else {
            do { try start(text) } catch { refuse(error.localizedDescription); return false }
        }
        refusal = nil
        // A second message can come before the first one fails.
        stoppedBefore = stopped ?? stoppedBefore
        stopped = nil
        return true
    }

    private func resumeFailed(_ failure: ResumeFailure) {
        if !failure.acceptedBefore { stopped = stoppedBefore }
        gone = ChatItem(kind: .gone, text: failure.reason)
        onResumeFailed?(failure)
    }

    private func returned(_ texts: [String], accepted: Bool) {
        if !accepted { stopped = stoppedBefore }
        for text in texts {
            if let index = sent.lastIndex(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines) == text }) { sent.remove(at: index) }
        }
        onReturned?(texts, accepted)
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
