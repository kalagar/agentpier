import SwiftUI

struct WorkspaceView: View {
    @Bindable var store: SessionStore
    @Bindable var panel: SidePanel
    let past: PastConversations
    let onAddProject: () -> Void
    let onRemoveProject: (Project) -> Void
    let onNewSession: () -> Void
    let onNewTerminal: () -> Void
    let onClose: (Session) -> Void
    let onNewChat: (Session) -> Void
    let onOpenPast: (PastConversation, Project) -> Void
    /// With a project: only its past conversations.
    let onSearch: (Project?) -> Void
    let onSettings: () -> Void
    @FocusState private var focusedPast: String?
    @FocusState private var focusedContinue: String?
    @FocusState private var listFocused: Bool
    @State private var columns = NavigationSplitViewVisibility.automatic

    var body: some View {
        NavigationSplitView(columnVisibility: $columns) {
            VStack(spacing: 0) {
                newChatButton
                searchButton
                projectsHeader
                List(selection: Binding(get: { store.selectedPath },
                                        set: { if let path = $0 { store.select(path: path) } })) {
                    ForEach(store.projects) { project in
                        ProjectItem(project: project, state: store.urgentState(of: project),
                                    missing: store.isMissing(project))
                            .contextMenu { Button("Remove Project…") { onRemoveProject(project) } }
                            .listRowBackground(RoundedRectangle(cornerRadius: Theme.Radius.row)
                                .fill(project.path == store.selectedPath ? Theme.Palette.selection : .clear)
                                .padding(.horizontal, 10))
                        if project.path == store.selectedPath {
                            pastList(in: project, compact: true).selectionDisabled()
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .focused($listFocused)
                // As in an outline: right goes into the project, left comes back.
                .onKeyPress(.rightArrow) {
                    guard focusedPast == nil, let project = store.selectedProject,
                          let first = past.conversations(in: project, except: []).first else { return .ignored }
                    focusedPast = first.key
                    return .handled
                }
                .onKeyPress(.leftArrow) {
                    guard focusedPast != nil else { return .ignored }
                    listFocused = true
                    return .handled
                }
                settingsButton
            }
            .zoomedDefaults()
            .background(Theme.Palette.sidebarBackground)
            .toolbar(removing: .sidebarToggle)
            .navigationSplitViewColumnWidth(min: 200, ideal: max(200, min(256.zoomed, 360)), max: max(360, 360.zoomed))
        } detail: {
            VStack(spacing: 0) {
                header
                tabContent
            }
            .ignoresSafeArea(.container, edges: .top)
            .background(Theme.Palette.windowBackground)
            .overlay(alignment: .top) { ZoomIndicator().padding(.top, WindowHeader.height + Theme.Space.sm) }
            .overlay(alignment: .leading) { Hairline(.vertical).ignoresSafeArea() }
            .zoomedDefaults()
            .frame(minWidth: 360)
            .inspector(isPresented: $panel.shown) {
                SidePanelView(panel: panel, project: store.selectedProject,
                              missing: store.selectedProject.map(store.isMissing) ?? false,
                              onCheckFolder: { store.folderChecks += 1 })
                    .ignoresSafeArea(.container, edges: .top)
                    .background(Theme.Palette.windowBackground)
                    .overlay(alignment: .leading) { Hairline(.vertical).ignoresSafeArea() }
                    .zoomedDefaults()
                    .inspectorColumnWidth(min: 280, ideal: max(280, min(340.zoomed, 420)), max: 800)
            }
        }
        // A folder may have been moved, deleted or put back in Finder.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.folderChecks += 1
            past.refresh(store.selectedProject)
        }
        .onChange(of: store.selectedPath, initial: true) { past.refresh(store.selectedProject) }
        // With less, the sidebar and the terminal panel would run out of the window.
        .frame(minWidth: panel.shown ? 900 : 640, minHeight: 540)
    }

    /// The tabs, level with the window's buttons. An open side panel has its own
    /// button to hide it.
    private var header: some View {
        HStack(spacing: 0) {
            if let project = store.selectedProject, !store.tabs(of: project).isEmpty {
                TabRow(store: store, project: project, onNewSession: onNewSession,
                       onNewTerminal: onNewTerminal, onClose: onClose)
            } else {
                Spacer(minLength: 0)
            }
            if !panel.shown {
                Button("Terminal Panel", systemImage: "sidebar.right") { panel.shown.toggle() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(IconButtonStyle(tint: Theme.Palette.textSecondary))
                    .padding(.trailing, Theme.Space.sm)
                    .help("Show the terminal panel (⌘J)")
            }
        }
        // Without the sidebar, the window's buttons are here.
        .padding(.leading, columns == .detailOnly ? 72 : 0)
        .modifier(WindowHeader())
    }

    private func pastList(in project: Project, compact: Bool) -> PastList {
        PastList(past: past, project: project, compact: compact,
                 focus: compact ? $focusedPast : $focusedContinue,
                 onOpen: { onOpenPast($0, project) }, onShowAll: { onSearch(project) })
    }

    private var newChatButton: some View {
        Button(action: onNewSession) {
            // In a narrow sidebar at a large zoom, the name matters more than its key.
            ViewThatFits(in: .horizontal) {
                newChatLabel(showsKey: true)
                newChatLabel(showsKey: false)
            }
            .font(Theme.Typeface.body)
            .padding(.horizontal, Theme.Space.md)
            .frame(height: 38.zoomed)
            .background(Theme.Palette.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(store.selectedProject == nil)
        .padding(Theme.Space.sm)
        .help("New chat in the selected project (⌘N)")
    }

    private func newChatLabel(showsKey: Bool) -> some View {
        HStack(spacing: Theme.Space.sm) {
            Image(systemName: "plus").foregroundStyle(store.selected?.accent ?? Theme.Palette.textSecondary)
            Text("New chat").lineLimit(1).minimumScaleFactor(showsKey ? 1 : 0.7).foregroundStyle(Theme.Palette.textPrimary)
            if showsKey {
                Spacer(minLength: 0)
                Text("⌘ N").font(Theme.Typeface.control).foregroundStyle(Theme.Palette.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Figma's "Search Field". It opens the palette, which has the real field.
    private var searchButton: some View {
        Button { onSearch(nil) } label: {
            HStack(spacing: Theme.Space.xs) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.Palette.textSecondary)
                Text("Search").foregroundStyle(Theme.Palette.textMuted).lineLimit(1)
                Spacer(minLength: 0)
                Text("⌘K")
                    .font(Theme.Typeface.key)
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .fixedSize()
                    .padding(.horizontal, 6.zoomed)
                    .padding(.vertical, 1.zoomed)
                    .background(Theme.Palette.popoverBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.key))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.key).strokeBorder(Theme.Palette.border))
                    .accessibilityHidden(true)
            }
            .font(Theme.Typeface.control)
            .padding(.horizontal, 10.zoomed)
            .frame(height: 32.zoomed)
            .background(Theme.Palette.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Theme.Palette.border))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding([.horizontal, .bottom], Theme.Space.sm)
        .help("Search tabs, past conversations, projects and actions (⌘K)")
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
                .padding(.horizontal, 20.zoomed)
                .frame(maxWidth: .infinity, minHeight: 44.zoomed, alignment: .leading)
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
                        NewSessionView(setup: setup, past: pastList(in: session.project, compact: false))
                    } else if let chat = session.chat {
                        ChatView(chat: chat, agent: session.agent, choices: session.modelAndEffort, directory: session.project.path,
                                 draft: Bindable(session).chatDraft, attachments: Bindable(session).chatAttachments, suggestion: Bindable(session).suggestion,
                                 recalled: session.recalled != nil, onArrow: session.recall, onAttach: session.attach,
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
            EmptyState(title: project.name, icon: "folder",
                       text: store.isMissing(project) ? project.missingText : "Open a chat or a terminal in this project.") {
                PushButton(title: "New Chat (⌘N)", action: onNewSession).buttonStyle(.borderedProminent)
                PushButton(title: "New Terminal (⌘T)", action: onNewTerminal)
            }
        } else {
            EmptyState(title: "No projects", icon: "folder",
                       text: "Add a project folder to work in it with Claude, Codex or a terminal.") {
                PushButton(title: "Add Project (⌘O)", action: onAddProject).buttonStyle(.borderedProminent)
            }
        }
    }
}

extension Session {
    /// The account's colour; a terminal has no account and stays neutral.
    var accent: Color { isTerminal ? Theme.Palette.textSecondary : agent.accent }
    /// Terminal tabs only.
    var shellState: String? { isTerminal ? shell.map { $0.ended ? "Ended" : "Running" } ?? "Not started" : nil }
}

/// A project in the sidebar, with what its tabs need from the user.
private struct ProjectItem: View {
    let project: Project
    let state: TabState?
    let missing: Bool

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            Image(systemName: missing ? "questionmark.folder" : "folder")
                .font(Theme.Typeface.standard)
                .foregroundStyle(Theme.Palette.textSecondary)
            VStack(alignment: .leading, spacing: 1.zoomed) {
                Text(project.name).font(Theme.Typeface.standard).lineLimit(1).foregroundStyle(Theme.Palette.textPrimary)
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
struct TabRow: View {
    let store: SessionStore
    let project: Project
    let onNewSession: () -> Void
    let onNewTerminal: () -> Void
    let onClose: (Session) -> Void
    @State private var width: CGFloat = 0

    /// Equal widths that fill the strip, until the tabs would get too narrow and the strip scrolls.
    static func tabWidth(strip: CGFloat, count: Int) -> CGFloat {
        let gaps = Theme.Space.xxs * CGFloat(count - 1)
        return max(min(140.zoomed, strip), (strip - gaps) / CGFloat(max(count, 1)))
    }

    var body: some View {
        let tabs = store.tabs(of: project)
        HStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: Theme.Space.xxs) {
                        ForEach(tabs) { session in
                            TabBox(session: session, state: store.state(of: session), selected: session.id == store.selected?.id,
                                   onSelect: { store.select(session) }, onClose: { onClose(session) })
                                .frame(width: Self.tabWidth(strip: width, count: tabs.count))
                                .id(session.id)
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
                .scrollIndicators(.never)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .onChange(of: [store.selected?.id.uuidString, "\(width) \(Zoom.shared.percent)"], initial: true) {
                    // Once the new tab has its place.
                    DispatchQueue.main.async { if let id = store.selected?.id { proxy.scrollTo(id) } }
                }
            }
            .padding(.leading, Theme.Space.sm)
            Menu("New Tab", systemImage: "plus") {
                Button("New Chat (⌘N)", action: onNewSession)
                Button("New Terminal (⌘T)", action: onNewTerminal)
            }
            .labelStyle(.iconOnly)
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .zoomedControl()
            .padding(.horizontal, Theme.Space.sm)
            .help("New chat or terminal")
        }
        .frame(height: WindowHeader.height)
    }
}

/// Figma's "Tab": the logo in the account's colour, the title, and once
/// started what the agent is doing.
struct TabBox: View {
    let session: Session
    let state: TabState
    let selected: Bool
    let onSelect: () -> Void
    let onClose: () -> Void
    @State private var hovered = false

    private var dimmed: Bool { !session.isTerminal && state == .stopped && !selected }
    private var fill: Color {
        selected ? Theme.Palette.selection : hovered ? Theme.Palette.hover : Theme.Palette.elevated
    }
    private var border: Color {
        session.isTerminal ? Theme.Palette.border : session.accent.opacity(selected ? 1 : Theme.Tint.tabBorder)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control)
        HStack(spacing: 0) {
            Button(action: onSelect) {
                HStack(spacing: Theme.Space.xs) {
                    icon.frame(width: 14.zoomed, height: 14.zoomed)
                    content
                }
                .padding(.leading, Theme.Space.sm)
                .padding(.trailing, Theme.Space.xs)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .help(session.shellState.map { "\(session.project.abbreviatedPath)\n\($0)" }
                  ?? "\(session.title)\n\(session.agent.label) · \(session.choices)")
            .accessibilityLabel(Self.spokenLabel(session, state))
            .accessibilityAddTraits(selected ? .isSelected : [])
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(Theme.font(11))
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .frame(width: 14.zoomed)
                    .padding(.trailing, Theme.Space.sm)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Close Tab")
            .help(selected ? "Close Tab (⌘W)" : "Close Tab")
        }
        .buttonStyle(.plain)
        .frame(height: 32.zoomed)
        .background(fill, in: shape)
        .overlay(shape.strokeBorder(border))
        .overlay(MiddleClick(action: onClose))
        .onHover { hovered = $0 }
        .contextMenu { Button("Close Tab", action: onClose) }
    }

    @ViewBuilder
    private var icon: some View {
        if session.isTerminal {
            Image(systemName: "terminal").font(Theme.font(12)).foregroundStyle(Theme.Palette.textSecondary)
        } else {
            BrandGlyph(mark: session.agent.mark, color: session.accent, size: 14).opacity(dimmed ? 0.6 : 1)
        }
    }

    /// The state's word goes before the title gets shorter than 120 points; its icon stays.
    private var content: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.Space.xs) { title; status(word: true) }
            HStack(spacing: Theme.Space.xs) { title.frame(idealWidth: 120.zoomed, maxWidth: .infinity, alignment: .leading); status(word: true) }
            HStack(spacing: Theme.Space.xs) { title; status(word: false) }
        }
    }

    private var title: some View {
        Text(session.title)
            .font(state == .needsYou ? Theme.Typeface.controlSemibold : Theme.Typeface.control)
            .lineLimit(1)
            .foregroundStyle(dimmed ? Theme.Palette.textMuted : Theme.Palette.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func status(word: Bool) -> some View {
        if let shell = session.shellState {
            if word { Text(shell).font(Theme.Typeface.secondary).foregroundStyle(Theme.Palette.textMuted).fixedSize() }
        } else if !session.isNew, state != .idle {
            HStack(spacing: 6.zoomed) {
                StateIcon(state: state)
                    .foregroundStyle(state == .finished ? Theme.Palette.success : statusColour)
                    .frame(width: 13.zoomed, height: 13.zoomed)
                if word { Text(state.rawValue).fontWeight(state == .needsYou ? .semibold : .regular) }
            }
            .font(Theme.Typeface.secondary)
            .foregroundStyle(statusColour)
            .fixedSize()
        }
    }

    private var statusColour: Color {
        state == .needsYou ? Theme.Palette.warning : dimmed ? Theme.Palette.textMuted : Theme.Palette.textSecondary
    }

    /// For VoiceOver: also what the tab has no room for, or leaves out.
    static func spokenLabel(_ session: Session, _ state: TabState) -> String {
        if let shell = session.shellState { return "\(session.title), \(shell)" }
        // Without a message, the account is the title.
        let account = session.title == session.agent.label ? [] : [session.agent.label]
        return ([session.title, state.rawValue] + account).joined(separator: ", ")
    }
}

/// Takes only clicks with the middle mouse button; everything else reaches the
/// views below.
private struct MiddleClick: NSViewRepresentable {
    let action: () -> Void

    final class ClickView: NSView {
        var action: () -> Void = {}

        override func hitTest(_ point: NSPoint) -> NSView? {
            guard let event = NSApp.currentEvent, [.otherMouseDown, .otherMouseUp].contains(event.type),
                  event.buttonNumber == 2 else { return nil }
            return super.hitTest(point)
        }

        // Without this, the click would go on to the views behind.
        override func otherMouseDown(with event: NSEvent) {}

        override func otherMouseUp(with event: NSEvent) {
            guard event.buttonNumber == 2, bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
            action()
        }
    }

    func makeNSView(context: Context) -> ClickView {
        let view = ClickView()
        view.setAccessibilityElement(false)
        return view
    }

    func updateNSView(_ view: ClickView, context: Context) { view.action = action }
}

struct StateIcon: View {
    let state: TabState

    var body: some View {
        switch state {
        case .working: ProgressView().controlSize(.mini).zoomedControl()
        case .needsYou: Image(systemName: "exclamationmark.circle.fill")
        case .finished: Image(systemName: "checkmark.circle.fill")
        case .stopped: Image(systemName: "stop.circle")
        case .idle: EmptyView()
        }
    }
}

/// Every state is written out, so colour is never the only cue.
struct StateLabel: View {
    let state: TabState

    var body: some View {
        HStack(spacing: Theme.Space.xxs) {
            StateIcon(state: state)
            Text(state.rawValue).lineLimit(1).fontWeight(state == .needsYou ? .semibold : .regular)
        }
        .foregroundStyle(state == .needsYou ? Theme.Palette.warning
                         : state == .finished ? Theme.Palette.success : Theme.Palette.textSecondary)
    }
}

/// The composer in a tab, with the shortcuts its hint bar shows.
private struct NewSessionView: View {
    @Bindable var setup: ComposerModel
    let past: PastList

    var body: some View {
        ComposerView(model: setup, past: past)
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
