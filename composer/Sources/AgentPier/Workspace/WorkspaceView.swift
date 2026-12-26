import SwiftUI

struct WorkspaceView: View {
    @Bindable var store: SessionStore
    @Bindable var panel: SidePanel
    let onNew: () -> Void
    let onClose: (Session) -> Void

    var body: some View {
        NavigationSplitView {
            List(selection: $store.selection) {
                ForEach(store.groups, id: \.project?.path) { group in
                    Section {
                        ForEach(group.sessions) { session in
                            SessionRow(session: session)
                                .tag(session.id)
                                .contextMenu { Button("Close Session") { onClose(session) } }
                        }
                    } header: {
                        Text(group.project?.name ?? "No project")
                            .help(group.project?.abbreviatedPath ?? "")
                    }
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

/// One session: account icon, first message, and what the agent is doing.
/// Every state is written out, so colour is never the only cue.
private struct SessionRow: View {
    let session: Session

    private var status: String? {
        if session.ended { return "Ended" }
        if session.needsYou { return "Needs you" }
        return session.busy ? "Working" : nil
    }

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            BrandGlyph(mark: session.agent.mark,
                       color: session.ended ? Theme.Palette.textMuted : session.agent.accent, size: 14)
            VStack(alignment: .leading, spacing: 1) {
                Text(session.title)
                    .lineLimit(1)
                    .foregroundStyle(session.ended ? Theme.Palette.textSecondary : Theme.Palette.textPrimary)
                HStack(spacing: Theme.Space.xxs) {
                    if session.needsYou {
                        Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Theme.Palette.warning)
                    } else if session.busy {
                        ProgressView().controlSize(.mini)
                    }
                    if let status {
                        Text(status)
                            .foregroundStyle(session.needsYou ? Theme.Palette.warning : Theme.Palette.textSecondary)
                            .fontWeight(session.needsYou ? .semibold : .regular)
                            .layoutPriority(1)
                        Text("·")
                    }
                    Text(session.agent.label).lineLimit(1)
                }
                .font(Theme.Typeface.caption)
                .foregroundStyle(Theme.Palette.textSecondary)
            }
        }
        .help(session.title)
        .accessibilityElement(children: .combine)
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
