import Foundation
import Observation

/// One tab: an agent session, or a terminal when `chat` is nil. It runs only in
/// the project that owns it.
@MainActor
@Observable
final class Session: Identifiable {
    let id = UUID()
    let project: Project
    private let fixedAgent: AgentID?
    private let fixedPreference: LaunchPreference?
    /// Agent/model/effort choices of a session that has not started yet.
    let setup: ComposerModel?
    let chat: DeferredChat?
    /// Terminal tabs only; nil while the project folder is missing.
    private(set) var shell: TerminalProcess?
    /// Text in the chat field. In memory only; never saved.
    var chatDraft = ""
    /// Turns that had finished when the user last left this tab.
    var seen = 0

    var isTerminal: Bool { chat == nil }
    var agent: AgentID { setup?.agent ?? fixedAgent ?? .fallback }
    /// The first line of the first message, so sessions in one project differ.
    var title: String {
        guard let chat else { return "Terminal" }
        let line = (chat.name ?? chat.firstMessage)?
            .split(whereSeparator: \.isNewline).first { !$0.allSatisfy(\.isWhitespace) }
        return line.map { $0.trimmingCharacters(in: .whitespaces) } ?? "New session"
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
    /// Text typed in the composer or the chat field but not sent yet.
    var hasDraft: Bool {
        !(locked || setup == nil ? chatDraft : setup?.prompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    /// Worth keeping the app running for: started and not ended, or a draft.
    var hasWork: Bool {
        guard let chat else { return !(shell?.ended ?? true) }
        return !chat.ended && (locked || hasDraft)
    }

    func state(front: Bool) -> TabState {
        TabState(turn: chat?.turn ?? TurnState(), asking: !(chat?.approvals.isEmpty ?? true),
                 ended: chat?.ended ?? false, front: front, seen: seen)
    }

    /// What is needed to reopen this session after a restart; nil until the
    /// agent has given the conversation an id.
    var saved: SavedSessions.Entry? {
        guard let id = chat?.sessionID else { return nil }
        return SavedSessions.Entry(id: id, agent: agent, project: project.path,
                                   model: setup?.model ?? fixedPreference?.model,
                                   effort: setup?.effort ?? fixedPreference?.effort)
    }

    /// A session from before a restart.
    init(agent: AgentID, project: Project, preference: LaunchPreference, chat: DeferredChat) {
        fixedAgent = agent
        self.project = project
        fixedPreference = preference
        setup = nil
        self.chat = chat
    }

    init(setup: ComposerModel, project: Project, chat: DeferredChat) {
        fixedAgent = nil
        self.project = project
        fixedPreference = nil
        self.setup = setup
        self.chat = chat
    }

    init(terminalIn project: Project) {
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

    var selectedProject: Project? { projects.first { $0.path == selectedPath } }
    var selected: Session? {
        guard let selectedPath else { return nil }
        return sessions.first { $0.id == selectedTabs[selectedPath] }
    }

    func tabs(of project: Project) -> [Session] { sessions.filter { $0.project.path == project.path } }

    func state(of session: Session) -> TabState { session.state(front: session.id == selected?.id) }

    /// The most urgent state among the project's tabs, if any needs attention.
    func urgentState(of project: Project) -> TabState? {
        let states = tabs(of: project).map(state)
        return TabState.urgent.first(where: states.contains)
    }

    func isMissing(_ project: Project) -> Bool {
        _ = folderChecks
        return !project.exists
    }

    // MARK: Restoring

    private var snapshot: SavedSessions {
        SavedSessions(selected: selected?.saved?.id, sessions: projects.flatMap(tabs).compactMap(\.saved))
    }

    func save() { snapshot.save() }

    /// Saves now and after every change to the sessions, the selection or an id.
    func keepSaved() {
        withObservationTracking { save() } onChange: { [weak self] in
            Task { @MainActor in self?.keepSaved() }
        }
    }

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

    func close(_ session: Session) {
        let path = session.project.path
        let tabs = tabs(of: session.project)
        guard let index = tabs.firstIndex(where: { $0.id == session.id }) else { return }
        session.stop()
        change {
            sessions.removeAll { $0.id == session.id }
            if selectedTabs[path] == session.id {
                selectedTabs[path] = (tabs.dropFirst(index + 1).first ?? tabs.prefix(index).last)?.id
            }
        }
    }

    /// Ends the project's tabs. Nothing on disk is touched.
    func remove(_ project: Project) {
        guard let index = projects.firstIndex(where: { $0.path == project.path }) else { return }
        tabs(of: project).forEach { $0.stop() }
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
    private var history: [ChatItem] = []
    private var loading = false
    /// Set when a restored session cannot continue.
    private var closed = false
    private let project: Project
    @ObservationIgnored private let make: (String) throws -> any AgentChat

    init(project: Project, make: @escaping (String) throws -> any AgentChat) {
        self.project = project
        self.make = make
        savedID = nil
    }

    /// A session from before a restart. `make` must resume `id`.
    init(restoring id: String, project: Project, make: @escaping (String) throws -> any AgentChat) {
        self.project = project
        self.make = make
        savedID = id
        name = "Loading…"
        loading = true
    }

    func restored(_ loaded: SessionHistory.Loaded) {
        loading = false
        name = loaded.name ?? "Earlier session"
        history = loaded.items
        if loaded.unreadable { note("Earlier messages can't be shown. You can still continue this conversation.") }
        if loaded.missing {
            closed = true
            note("This conversation is no longer available. You can close this tab.")
        } else if !project.exists {
            refuse(project.missingText)
        }
    }

    private func note(_ text: String) { history.append(ChatItem(kind: .notice, text: text)) }
    private func refuse(_ text: String) { refusal = ChatItem(kind: .notice, text: text) }

    var sessionID: String? { inner?.sessionID ?? savedID }

    var started: Bool { inner != nil }
    var items: [ChatItem] { history + (inner?.items ?? []) + (refusal.map { [$0] } ?? []) }
    var approvals: [ApprovalRequest] { inner?.approvals ?? [] }
    var turn: TurnState { inner?.turn ?? TurnState() }
    var ended: Bool { closed || inner?.ended ?? false }

    /// Starts the agent with the first message; throws if it cannot start.
    func start(_ text: String) throws {
        inner = try make(text)
        firstMessage = text
        DaysLog.record()
    }

    func send(_ text: String) -> Bool {
        guard !loading, !ended, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        guard project.exists else { refuse(project.missingText); return false }
        if let inner {
            guard inner.send(text) else { return false }
            DaysLog.record()
        } else {
            do { try start(text) } catch { refuse(error.localizedDescription); return false }
        }
        refusal = nil
        return true
    }

    func interrupt() { inner?.interrupt() }
    func stop() { inner?.stop() }
    func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {
        inner?.allow(request, always: always, answers: answers)
    }
    func deny(_ request: ApprovalRequest) { inner?.deny(request) }
}
