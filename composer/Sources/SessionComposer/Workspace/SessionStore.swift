import Foundation
import Observation

@MainActor
@Observable
final class Session: Identifiable {
    let id = UUID()
    let title: String
    let agent: AgentID
    let project: Project
    /// Set for terminal sessions; nil when `chat` drives a native view.
    let scriptPath: String?
    let chat: (any AgentChat)?
    var terminalEnded = false
    var ended: Bool { chat?.ended ?? terminalEnded }

    init(title: String, agent: AgentID, project: Project,
         scriptPath: String? = nil, chat: (any AgentChat)? = nil) {
        self.title = title
        self.agent = agent
        self.project = project
        self.scriptPath = scriptPath
        self.chat = chat
    }
}

@MainActor
@Observable
final class SessionStore {
    var sessions: [Session] = []
    var selection: UUID?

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
