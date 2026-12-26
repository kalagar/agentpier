import SwiftUI

struct WorkspaceView: View {
    @Bindable var store: SessionStore
    @Bindable var panel: SidePanel
    let onNew: () -> Void
    let onClose: (Session) -> Void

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
                    .contextMenu { Button("Close Session") { onClose(session) } }
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 220)
            .toolbar { Button("New Session", systemImage: "plus", action: onNew) }
        } detail: {
            ZStack {
                // Every session view stays alive; only the selected one is visible.
                ForEach(store.sessions) { session in
                    let selected = session.id == store.selection
                    Group {
                        if let setup = session.setup, !session.locked {
                            // Not started yet: the composer picks agent, project, model, effort.
                            NewSessionView(setup: setup)
                        } else if let chat = session.chat {
                            ChatView(chat: chat, agent: session.agent,
                                     directory: session.project?.path ?? NSHomeDirectory(),
                                     draft: Bindable(session).chatDraft)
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
            .inspector(isPresented: $panel.shown) {
                SidePanelView(panel: panel, project: store.selected?.project)
                    .inspectorColumnWidth(min: 280, ideal: 420, max: 800)
            }
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Spacer() // pushes the button to the window's right edge
                    Button("Terminal Panel", systemImage: "sidebar.right") { panel.shown.toggle() }
                        .help("Show or hide the terminal panel (⌘J)")
                }
            }
        }
    }
}

/// The standalone composer, with the shortcuts its hint bar shows.
private struct NewSessionView: View {
    @Bindable var setup: ComposerModel

    var body: some View {
        ComposerView(model: setup)
            .background {
                Group {
                    Button("Start") { setup.start() }.keyboardShortcut(.return, modifiers: .command)
                    Button("Browse") { setup.browse() }.keyboardShortcut("o", modifiers: .command)
                    Button("Projects") { setup.popover = .project }.keyboardShortcut("f", modifiers: .command)
                    ForEach(Array(AgentID.allCases.prefix(9).enumerated()), id: \.offset) { index, agent in
                        Button(agent.label) { setup.selectAgent(agent) }
                            .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                    }
                }
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
    }
}
