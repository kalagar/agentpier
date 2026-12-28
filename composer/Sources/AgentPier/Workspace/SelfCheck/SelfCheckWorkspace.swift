import AppKit
import SwiftUI
import os

extension SessionHistory {
    /// Blocked tabs and the new chat, without a window. Nothing is sent.
    @MainActor
    static func checkWorkspace() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let agent = AgentID.allCases.last!
        let reason = WorkspaceController.blockedText
        let started = SavedTab(
            id: UUID(), project: project.path, agent: agent, model: "m", effort: "high",
            conversation: "c1")
        let unstarted = SavedTab(id: UUID(), project: project.path, agent: agent)
        let store = SessionStore(folder: folder)
        store.open(project)
        let free = WorkspaceController(store: store)
        let blocked = WorkspaceController(store: store, blocked: [started.id, unstarted.id])

        let chat = blocked.session(for: started, in: project, text: "keep")
        chat.chat.restored(Loaded())
        precondition(!chat.chat.send("x") && !chat.chat.started && chat.chatDraft == "keep")
        precondition(chat.chat.items.last!.text == reason && !chat.usable)
        let composer = blocked.session(for: unstarted, in: project, text: "keep")
        precondition(composer.setup!.errorMessage == reason && !composer.usable)
        do {
            try composer.setup!.onLaunch!(
                LaunchRequest(agent: agent, project: project, model: nil, effort: nil, prompt: "x"))
            preconditionFailure("ran beside a leftover agent")
        } catch { precondition(error.localizedDescription == reason) }
        precondition(!composer.chat.started && composer.setup!.prompt == "keep")

        let old = free.session(for: started, in: project, text: "unsent")
        precondition(old.usable && free.session(for: unstarted, in: project, text: "").usable)
        store.add(old)
        free.newChat(from: old)
        let new = store.selected!
        precondition(
            new !== old && store.sessions.count == 2 && new.project == project && new.agent == agent
        )
        precondition(
            new.saved.model == "m" && new.saved.effort == "high" && new.setup!.prompt == "unsent")
        precondition(old.chatDraft.isEmpty && !new.chat.started && !new.busy && !old.chat.started)

        // Permission, model and effort of every tab come back, from the file as well.
        for agent in [
            AgentID.allCases.first { $0.provider == .claude }!,
            AgentID.allCases.first { $0.provider == .codex }!,
        ] {
            let modes = PermissionMode.offered(for: agent.provider)
            for mode in modes {
                for conversation in ["c2", nil] {
                    let tab = SavedTab(
                        id: UUID(), project: project.path, agent: agent, model: "m", effort: "high",
                        permission: mode.rawValue, conversation: conversation)
                    let read = try! JSONDecoder().decode(
                        SavedTab.self, from: JSONEncoder().encode(tab))
                    let session = free.session(for: read, in: project, text: "")
                    precondition(
                        (session.setup?.permission ?? session.chat.permission) == mode
                            && session.saved == tab, "\(mode) \(session.saved)")
                }
            }
            // A pick in either kind of tab is saved with it.
            for conversation in ["c2", nil] {
                let session = free.session(
                    for: SavedTab(
                        id: UUID(), project: project.path, agent: agent, conversation: conversation),
                    in: project, text: "")
                if let setup = session.setup {
                    setup.selectPermission(modes.last!)
                } else {
                    session.chat.setPermission(modes.last!)
                }
                precondition(session.saved.permission == modes.last!.rawValue)
            }
            // The next new chat starts with the choices picked last. A reopened one keeps its own.
            let first = ComposerModel(agent: agent, project: project)
            precondition(first.permission == modes.last!)
            first.selectPermission(modes[1])
            first.selectEffort("high")
            let next = ComposerModel(
                agent: agent,
                project: Project(path: "/nonexistent/other", lastOpened: nil, isFavorite: false))
            precondition(
                next.permission == modes[1] && next.store.preference(for: agent).effort == "high")
            let kept = free.session(
                for: SavedTab(
                    id: UUID(), project: project.path, agent: agent, permission: modes[2].rawValue),
                in: project, text: "")
            precondition(kept.setup!.permission == modes[2])
        }
        // A name from a later version, or none, is the account's setting.
        precondition(
            PermissionMode(saved: "later", for: .claude) == nil
                && PermissionMode(saved: nil, for: .codex) == nil)
        precondition(
            PermissionMode.account.saved(for: .codex) == nil
                && PermissionMode.custom.saved(for: .codex) == nil)
    }

}
