import SwiftUI

struct WorkspaceView: View {
    @Bindable var store: SessionStore
    let onNew: () -> Void

    var body: some View {
        NavigationSplitView {
            List(selection: $store.selection) {
                ForEach(store.sessions) { session in
                    HStack {
                        Circle().fill(session.ended ? .gray : session.agent.accent).frame(width: 8, height: 8)
                        VStack(alignment: .leading) {
                            Text(session.title).lineLimit(1)
                            Text(session.agent.label).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .tag(session.id)
                    .contextMenu { Button("Close Session") { store.close(session) } }
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 220)
            .toolbar { Button("New Session", systemImage: "plus", action: onNew) }
        } detail: {
            HStack(spacing: 0) {
            ZStack {
                // Every session view stays alive; only the selected one is visible.
                ForEach(store.sessions) { session in
                    let selected = session.id == store.selection
                    Group {
                        if let chat = session.chat {
                            ChatView(chat: chat, agent: session.agent,
                                     directory: session.project?.path ?? NSHomeDirectory())
                        } else {
                            TerminalHost(session: session)
                        }
                    }
                        .opacity(selected ? 1 : 0)
                        .allowsHitTesting(selected)
                        .disabled(!selected)
                }
                if store.sessions.isEmpty {
                    ContentUnavailableView {
                        Label("No sessions", systemImage: "terminal")
                    } description: {
                        Text("Start Claude or Codex in any project.")
                    } actions: {
                        Button("New Session (⌘N)", action: onNew).buttonStyle(.borderedProminent)
                    }
                }
            }
            if let session = store.selected, let setup = session.setup {
                Divider()
                SessionSetupPanel(setup: setup, locked: session.locked)
            }
            }
        }
    }
}
