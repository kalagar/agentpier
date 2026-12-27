import SwiftUI

struct WorkspaceView: View {
    @Bindable var store: SessionStore
    @Bindable var panel: SidePanel
    let onAddProject: () -> Void
    let onRemoveProject: (Project) -> Void
    let onNewSession: () -> Void
    let onNewTerminal: () -> Void
    let onClose: (Session) -> Void
    let onNewChat: (Session) -> Void
    let onSettings: () -> Void

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                newChatButton
                projectsHeader
                List(selection: Binding(get: { store.selectedPath },
                                        set: { if let path = $0 { store.select(path: path) } })) {
                    ForEach(store.projects) { project in
                        ProjectItem(project: project, state: store.urgentState(of: project),
                                    missing: store.isMissing(project))
                            .contextMenu { Button("Remove Project…") { onRemoveProject(project) } }
                    }
                }
                .scrollContentBackground(.hidden)
                settingsButton
            }
            .background(Theme.Palette.sidebarBackground)
            .navigationSplitViewColumnWidth(min: 200, ideal: 256, max: 360)
        } detail: {
            VStack(spacing: 0) {
                if let project = store.selectedProject, !store.tabs(of: project).isEmpty {
                    TabRow(store: store, project: project, onNewSession: onNewSession,
                           onNewTerminal: onNewTerminal, onClose: onClose)
                }
                tabContent
            }
            .frame(minWidth: 360)
            .inspector(isPresented: $panel.shown) {
                SidePanelView(panel: panel, project: store.selectedProject,
                              missing: store.selectedProject.map(store.isMissing) ?? false,
                              onCheckFolder: { store.folderChecks += 1 })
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
        // A folder may have been moved, deleted or put back in Finder.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.folderChecks += 1
        }
        // With less, the sidebar and the terminal panel would run out of the window.
        .frame(minWidth: panel.shown ? 900 : 640, minHeight: 540)
    }

    private var newChatButton: some View {
        Button(action: onNewSession) {
            HStack(spacing: Theme.Space.sm) {
                Image(systemName: "plus").foregroundStyle(store.selected?.accent ?? Theme.Palette.textSecondary)
                Text("New chat").foregroundStyle(Theme.Palette.textPrimary)
                Spacer()
                Text("⌘ N").font(Theme.Typeface.control).foregroundStyle(Theme.Palette.textSecondary)
                    .accessibilityHidden(true)
            }
            .font(Theme.Typeface.body)
            .padding(.horizontal, Theme.Space.md)
            .frame(height: 38)
            .background(Theme.Palette.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(store.selectedProject == nil)
        .padding(Theme.Space.sm)
        .help("New chat in the selected project (⌘N)")
    }

    private var projectsHeader: some View {
        HStack {
            Text("Projects")
                .font(Theme.Typeface.secondary.weight(.medium))
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Add Project", systemImage: "folder.badge.plus", action: onAddProject)
                .labelStyle(.iconOnly)
                .buttonStyle(IconButtonStyle())
                .help("Add a project folder (⌘O)")
        }
        .padding(.horizontal, Theme.Space.md)
    }

    private var settingsButton: some View {
        Button(action: onSettings) {
            Label("Settings", systemImage: "gearshape")
                .font(Theme.Typeface.body)
                .foregroundStyle(Theme.Palette.textSecondary)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.bottom, Theme.Space.xs)
        .help("Settings (⌘,)")
    }

    private var tabContent: some View {
        ZStack {
            // Every session view stays alive; only the selected one is visible.
            ForEach(store.sessions.filter { !$0.isTerminal }) { session in
                let selected = session.id == store.selected?.id
                Group {
                    if let setup = session.setup, !session.locked {
                        // Not started yet: the composer picks agent, model, effort.
                        NewSessionView(setup: setup)
                    } else if let chat = session.chat {
                        ChatView(chat: chat, agent: session.agent, directory: session.project.path,
                                 draft: Bindable(session).chatDraft, suggestion: Bindable(session).suggestion,
                                 onNewChat: { onNewChat(session) })
                    }
                }
                    .opacity(selected ? 1 : 0)
                    .allowsHitTesting(selected)
                    .disabled(!selected)
                    .accessibilityHidden(!selected)
            }
            // Only the selected terminal is in the window, so a hidden shell
            // never has keyboard focus. The shells themselves keep running.
            if let tab = store.selected, tab.isTerminal {
                Group {
                    if let shell = tab.shell {
                        ShellHost(shell: shell).padding(Theme.Space.xxs)
                    } else {
                        ShellPlaceholder(project: tab.project, missing: store.isMissing(tab.project)) {
                            store.folderChecks += 1
                            tab.openShell()
                        }
                    }
                }
                .id(tab.id)
            }
            if store.selected == nil { emptyState }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var emptyState: some View {
        if let project = store.selectedProject {
            ContentUnavailableView {
                Label(project.name, systemImage: "folder")
            } description: {
                Text(store.isMissing(project) ? project.missingText : "Open a chat or a terminal in this project.")
            } actions: {
                Button("New Chat (⌘N)", action: onNewSession).buttonStyle(.borderedProminent)
                Button("New Terminal (⌘T)", action: onNewTerminal)
            }
        } else {
            ContentUnavailableView {
                Label("No projects", systemImage: "folder")
            } description: {
                Text("Add a project folder to work in it with Claude, Codex or a terminal.")
            } actions: {
                Button("Add Project (⌘O)", action: onAddProject).buttonStyle(.borderedProminent)
            }
        }
    }
}

private extension Session {
    /// The provider's colour; a terminal has no provider and stays neutral.
    var accent: Color { isTerminal ? Theme.Palette.textSecondary : agent.accent }
}

/// A project in the sidebar, with what its tabs need from the user.
private struct ProjectItem: View {
    let project: Project
    let state: TabState?
    let missing: Bool

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            Image(systemName: missing ? "questionmark.folder" : "folder")
                .foregroundStyle(Theme.Palette.textSecondary)
            VStack(alignment: .leading, spacing: 1) {
                Text(project.name).lineLimit(1).foregroundStyle(Theme.Palette.textPrimary)
                Group {
                    if missing { Text("Folder not found").foregroundStyle(Theme.Palette.warning) }
                    if let state { StateLabel(state: state) }
                }
                .font(Theme.Typeface.caption)
            }
        }
        .help(missing ? project.missingText : project.abbreviatedPath)
        .accessibilityElement(children: .combine)
    }
}

/// The selected project's tabs, which share the width, and the menu that opens
/// a new one.
private struct TabRow: View {
    let store: SessionStore
    let project: Project
    let onNewSession: () -> Void
    let onNewTerminal: () -> Void
    let onClose: (Session) -> Void
    @State private var width: CGFloat = 0
    /// Narrower tabs would hide their title; the row scrolls instead.
    private let minTabWidth: CGFloat = 170

    var body: some View {
        let tabs = store.tabs(of: project)
        HStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: 0) {
                        ForEach(tabs) { tab($0).frame(width: max(minTabWidth, width / CGFloat(tabs.count))) }
                    }
                }
                .scrollIndicators(.never)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .onChange(of: [store.selected?.id.uuidString, "\(width)"], initial: true) {
                    // Once the new tab has its place.
                    DispatchQueue.main.async { if let id = store.selected?.id { proxy.scrollTo(id) } }
                }
            }
            Menu("New Tab", systemImage: "plus") {
                Button("New Chat (⌘N)", action: onNewSession)
                Button("New Terminal (⌘T)", action: onNewTerminal)
            }
            .labelStyle(.iconOnly)
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .padding(.horizontal, Theme.Space.sm)
            .help("New chat or terminal")
        }
        .frame(height: 46)
        .background(Theme.Palette.windowBackground)
    }

    private func tab(_ session: Session) -> some View {
        let selected = session.id == store.selected?.id
        let accent = session.accent
        return HStack(spacing: Theme.Space.xxs) {
            Button { store.select(session) } label: {
                SessionRow(session: session, state: store.state(of: session), selected: selected)
                    .padding(.leading, 20) // as wide as the close button, so the name is centred
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .accessibilityAddTraits(selected ? .isSelected : [])
            Button("Close Tab", systemImage: "xmark") { onClose(session) }
                .labelStyle(.iconOnly)
                .imageScale(.small)
                .foregroundStyle(Theme.Palette.textSecondary)
                .frame(width: 16, height: 24)
                .contentShape(Rectangle())
                .help(selected ? "Close Tab (⌘W)" : "Close Tab")
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Theme.Space.xs)
        .background(selected ? accent.opacity(Theme.Tint.activeTab) : .clear)
        .overlay(alignment: .bottom) { if selected { accent.frame(height: 2) } }
        .contextMenu { Button("Close Tab") { onClose(session) } }
        .id(session.id)
    }
}

/// One tab: its account, and once started its title and what the agent is doing.
private struct SessionRow: View {
    let session: Session
    let state: TabState
    let selected: Bool

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            if session.isTerminal {
                Image(systemName: "terminal").foregroundStyle(Theme.Palette.textSecondary)
            } else {
                Circle().fill(state == .stopped ? Theme.Palette.textMuted : session.accent)
                    .frame(width: 8, height: 8)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(session.title)
                    .font(Theme.Typeface.bodyMedium)
                    .lineLimit(1)
                    .foregroundStyle(selected ? Theme.Palette.textPrimary : Theme.Palette.textSecondary)
                if !session.isNew {
                    HStack(spacing: Theme.Space.xxs) {
                        if session.isTerminal {
                            Text(session.shell.map { $0.ended ? "Ended" : "Running" } ?? "Not started")
                        } else {
                            StateLabel(state: state).layoutPriority(1)
                            Text("·")
                            Text(session.agent.label).lineLimit(1)
                        }
                    }
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(Theme.Palette.textSecondary)
                }
            }
        }
        .help(session.isTerminal ? session.project.abbreviatedPath
              : "\(session.title)\n\(session.agent.label) · \(session.choices)")
        .accessibilityElement(children: .combine)
    }
}

/// Every state is written out, so colour is never the only cue.
private struct StateLabel: View {
    let state: TabState

    var body: some View {
        HStack(spacing: Theme.Space.xxs) {
            switch state {
            case .working: ProgressView().controlSize(.mini)
            case .needsYou: Image(systemName: "exclamationmark.circle.fill")
            case .finished: Image(systemName: "checkmark.circle.fill")
            case .stopped: Image(systemName: "stop.circle")
            case .idle: EmptyView()
            }
            Text(state.rawValue).lineLimit(1).fontWeight(state == .needsYou ? .semibold : .regular)
        }
        .foregroundStyle(state == .needsYou ? Theme.Palette.warning
                         : state == .finished ? Theme.Palette.success : Theme.Palette.textSecondary)
    }
}

/// The composer in a tab, with the shortcuts its hint bar shows.
private struct NewSessionView: View {
    @Bindable var setup: ComposerModel

    var body: some View {
        ComposerView(model: setup)
            .background {
                Group {
                    Button("Start") { setup.start() }.keyboardShortcut(.return, modifiers: .command)
                    Button("Model") { setup.toggle(.model) }.keyboardShortcut("m", modifiers: [.command, .shift])
                    Button("Effort") { setup.toggle(.effort) }.keyboardShortcut("e", modifiers: [.command, .shift])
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
