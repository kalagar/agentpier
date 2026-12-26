import Foundation
import Observation

@MainActor
@Observable
final class Session: Identifiable {
    let id = UUID()
    private let fixedAgent: AgentID?
    private let fixedProject: Project?
    /// Agent/model/effort/project choices of a session that has not started yet.
    let setup: ComposerModel?
    /// Set for terminal sessions; nil when `chat` drives a native view.
    let scriptPath: String?
    let chat: (any AgentChat)?
    var terminalEnded = false
    /// Text in the chat field. In memory only; never saved.
    var chatDraft = ""
    var ended: Bool { chat?.ended ?? terminalEnded }

    var agent: AgentID { setup?.agent ?? fixedAgent ?? .fallback }
    var project: Project? { setup?.project ?? fixedProject }
    /// The first line of the first message, so sessions in one project differ.
    var title: String {
        if scriptPath != nil { return "Sign in" }
        let line = (chat as? DeferredChat)?.firstMessage?
            .split(whereSeparator: \.isNewline).first { !$0.allSatisfy(\.isWhitespace) }
        return line.map { $0.trimmingCharacters(in: .whitespaces) } ?? "New session"
    }
    /// Options can only change until the first message starts the agent.
    var locked: Bool { (chat as? DeferredChat)?.started ?? true }

    var busy: Bool { chat?.busy ?? false }
    /// Stopped until the user approves a tool or answers a question.
    var needsYou: Bool { !(chat?.approvals.isEmpty ?? true) }
    /// Text typed in the composer or the chat field but not sent yet.
    var hasDraft: Bool {
        !(locked ? chatDraft : setup?.prompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    /// Worth keeping the app running for: started and not ended, or a draft.
    var hasWork: Bool { !ended && (locked || hasDraft) }

    init(agent: AgentID, project: Project, scriptPath: String? = nil, chat: (any AgentChat)? = nil) {
        fixedAgent = agent
        fixedProject = project
        setup = nil
        self.scriptPath = scriptPath
        self.chat = chat
    }

    init(setup: ComposerModel, chat: DeferredChat) {
        fixedAgent = nil
        fixedProject = nil
        self.setup = setup
        scriptPath = nil
        self.chat = chat
    }
}

@MainActor
@Observable
final class SessionStore {
    var sessions: [Session] = []
    var selection: UUID?

    var selected: Session? { sessions.first { $0.id == selection } }

    /// Sessions by project folder, in the order each project was first opened.
    var groups: [(project: Project?, sessions: [Session])] {
        var order: [String?] = []
        let byPath = Dictionary(grouping: sessions) { $0.project?.path }
        for session in sessions where !order.contains(session.project?.path) { order.append(session.project?.path) }
        return order.map { path in (byPath[path]?.first?.project, byPath[path] ?? []) }
    }

    func add(_ session: Session) {
        sessions.append(session)
        selection = session.id
    }

    func close(_ session: Session) {
        guard let index = sessions.firstIndex(where: { $0.id == session.id }) else { return }
        session.chat?.stop()
        sessions.remove(at: index)
        if selection == session.id { selection = sessions.last?.id }
    }
}

/// A chat whose agent process starts with the first message, so the options
/// in the side panel can still change until then.
@MainActor
@Observable
final class DeferredChat: AgentChat {
    private var inner: (any AgentChat)?
    private var failures: [ChatItem] = []
    private(set) var firstMessage: String?
    @ObservationIgnored private let make: (String) throws -> any AgentChat

    init(make: @escaping (String) throws -> any AgentChat) { self.make = make }

    var started: Bool { inner != nil }
    var items: [ChatItem] { failures + (inner?.items ?? []) }
    var approvals: [ApprovalRequest] { inner?.approvals ?? [] }
    var busy: Bool { inner?.busy ?? false }
    var ended: Bool { inner?.ended ?? false }

    /// Starts the agent with the first message; throws if it cannot start.
    func start(_ text: String) throws {
        inner = try make(text)
        firstMessage = text
    }

    func send(_ text: String) -> Bool {
        if let inner { return inner.send(text) }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        do { try start(text) } catch {
            failures = [ChatItem(kind: .notice, text: error.localizedDescription)]
            return false
        }
        return true
    }

    func interrupt() { inner?.interrupt() }
    func stop() { inner?.stop() }
    func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {
        inner?.allow(request, always: always, answers: answers)
    }
    func deny(_ request: ApprovalRequest) { inner?.deny(request) }
}
