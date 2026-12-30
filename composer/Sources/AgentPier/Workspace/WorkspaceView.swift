import SwiftUI

struct WorkspaceView: View {
    @Bindable var store: SessionStore
    @Bindable var panel: SidePanel
    let past: PastConversations
    let onAddProject: () -> Void
    let onRemoveProject: (Project) -> Void
    let onNewSession: () -> Void
    let onNewSideTab: (SideTab.Kind) -> Void
    let onClose: (Session) -> Void
    let onCloseSide: (SideTab, Session) -> Void
    let onNewChat: (Session) -> Void
    let onOpenPast: (PastConversation, Project) -> Void
    /// With a project: only its past conversations.
    let onSearch: (Project?) -> Void
    let onSettings: () -> Void
    var onUsage: (AgentID) -> Void = { _ in }
    var onSignIn: (AgentID) -> Void = { _ in }
    var onMcp: () -> Void = {}
    var onTasks: () -> Void = {}
    /// Only the chat's own minimum limits the columns. AppKit crashes with infinity.
    private static let anyWidth: CGFloat = 10_000
    @FocusState private var focusedPast: String?
    @FocusState private var focusedContinue: String?
    @FocusState private var listFocused: Bool
    @State private var columns = NavigationSplitViewVisibility.automatic
    @State private var openInShown = false

    var body: some View {
        VStack(spacing: 0) {
            split
            if Theme.isTerminal { StatusBar(project: store.selectedProject, chat: store.selected) }
        }
        // Also when a turn ends, or a new chat takes another account.
        .onChange(of: statusKey, initial: true) { readStatus() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in readStatus() }
        // With less, the sidebar and the side panel would run out of the window.
        .frame(minWidth: panel.shown ? 900 : 640, minHeight: 540)
    }

    /// What makes the branch and the limit worth reading again.
    private var statusKey: [String] {
        let chat = store.selected
        return [chat?.id.uuidString ?? "", store.selectedPath ?? "", chat.map { "\($0.agent)" } ?? "",
                // Also a tab behind, which works in the same folder.
                store.sessions.filter { $0.project.path == store.selectedPath }.map { $0.chat.busy ? "1" : "0" }.joined(),
                "\(Theme.isTerminal)"]
    }

    private func readStatus() {
        if let path = store.selectedPath { FolderStatus.shared.readGit(path) }
        // Only the status bar shows it.
        if Theme.isTerminal, let agent = store.selected?.agent { FolderStatus.shared.readUsage(agent) }
    }

    private var split: some View {
        NavigationSplitView(columnVisibility: $columns) {
            VStack(spacing: 0) {
                // Terminal opens a chat with the "+" after the tabs.
                if !Theme.isTerminal { newChatButton }
                if Theme.isTerminal { terminalSearch } else { searchButton }
                if !Theme.isTerminal { projectsHeader }
                if Theme.isTerminal, store.projects.isEmpty { terminalNoProjects }
                List(selection: Binding(get: { store.selectedPath },
                                        set: { if let path = $0 { store.select(path: path) } })) {
                    ForEach(store.projects) { project in
                        ProjectItem(project: project, state: store.urgentState(of: project),
                                    missing: store.isMissing(project),
                                    open: project.path == store.selectedPath)
                            .contextMenu { Button("Remove Project…") { onRemoveProject(project) } }
                            .listRowBackground(RoundedRectangle(cornerRadius: Theme.Radius.row)
                                .fill(project.path == store.selectedPath ? Theme.Palette.selection : .clear)
                                .padding(.horizontal, Theme.isTerminal ? 0 : 10)
                                .background(NoSystemSelection()))
                        if project.path == store.selectedPath {
                            pastList(in: project, compact: true).selectionDisabled()
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .focused($listFocused)
                // As in an outline: right goes into the project, left comes back.
                .onKeyPress(.rightArrow) {
                    guard focusedPast == nil, let project = store.selectedProject else { return .ignored }
                    let listed = past.conversations(in: project, except: [])
                    guard let first = store.pinned(in: project, listed: listed).first ?? listed.first else { return .ignored }
                    focusedPast = first.key
                    return .handled
                }
                .onKeyPress(.leftArrow) {
                    guard focusedPast != nil else { return .ignored }
                    listFocused = true
                    return .handled
                }
                if Theme.isTerminal { terminalSettings } else { settingsButton }
            }
            .modifier(PaneFrame(title: "projects"))
            .zoomedDefaults()
            .background(Theme.Palette.sidebarBackground)
            .toolbar(removing: .sidebarToggle)
            .navigationSplitViewColumnWidth(min: 200, ideal: max(200, min(256.zoomed, 360)), max: Self.anyWidth)
        } detail: {
            ZStack {
                // Hidden rather than removed, so it stays as it is.
                VStack(spacing: 0) {
                    header
                    tabContent
                        .modifier(PaneFrame(title: chatTitle, colour: chatFrameColour,
                                            fill: Theme.Palette.windowBackground))
                }
                .opacity(panel.maximized ? 0 : 1)
                .allowsHitTesting(!panel.maximized)
                .disabled(panel.maximized)
                .accessibilityHidden(panel.maximized)
                if panel.maximized { sidePanel }
            }
            .ignoresSafeArea(.container, edges: .top)
            .background(Theme.Palette.windowBackground)
            // Here, or the chat would be in front of it.
            .overlay(alignment: .topTrailing) { openInMenu.ignoresSafeArea(.container, edges: .top) }
            .onChange(of: [store.selectedPath, store.selected?.id.uuidString]) { openInShown = false }
            .overlay(alignment: .top) { ZoomIndicator().padding(.top, WindowHeader.height + Theme.Space.sm) }
            .overlay(alignment: .leading) { Hairline(.vertical).ignoresSafeArea() }
            .zoomedDefaults()
            .frame(minWidth: 360)
            .inspector(isPresented: Binding(get: { panel.shown && !panel.maximized },
                                            set: { if !panel.maximized { panel.shown = $0 } })) {
                // A terminal or page has one view, which can only be in one place.
                Group { if !panel.maximized { sidePanel } else { Color.clear } }
                    .ignoresSafeArea(.container, edges: .top)
                    .background(Theme.Palette.windowBackground)
                    .overlay(alignment: .leading) { Hairline(.vertical).ignoresSafeArea() }
                    .zoomedDefaults()
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { panel.currentWidth = $0 } // Also while hidden: opening it may report nothing new.
                    .inspectorColumnWidth(min: SidePanel.minWidth, ideal: panel.width ?? max(SidePanel.minWidth, min(340.zoomed, 420)), max: Self.anyWidth)
            }
            // Or a wide sidebar pushes the side panel out of a small window.
            .frame(minWidth: panel.shown && !panel.maximized ? 361 + SidePanel.minWidth : 360)
        }
        // A folder may have been moved, deleted or put back in Finder.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.folderChecks += 1
            past.refresh(store.selectedProject)
        }
        .onChange(of: store.selectedPath, initial: true) { past.refresh(store.selectedProject) }
    }

    private var chatTitle: String {
        guard let chat = store.selected else { return "agentpier" }
        return "\(chat.agent.provider.rawValue) · \(chat.isNew ? "new-chat" : chat.title)"
    }

    /// Red while the pane shows that its agent did not start.
    private var chatFrameColour: Color {
        guard let chat = store.selected else { return Theme.Palette.accountOrange }
        let failed = chat.isNew
            ? chat.setup.map { $0.failedStart != nil && $0.errorMessage == $0.failedStart } ?? false
            : chat.chat.items.last?.failedStart == true
        return failed ? Theme.Palette.error : chat.accent
    }

    private var terminalNoProjects: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text("no projects").foregroundStyle(Theme.Palette.textMuted)
            Button(action: onAddProject) {
                Text("[ + add project ⌘O ]")
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .padding(.horizontal, Theme.Space.xs)
                    .padding(.vertical, 4.zoomed)
                    .overlay(Rectangle().strokeBorder(Theme.Palette.border))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add Project")
        }
        .font(Theme.Typeface.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Space.sm)
    }

    /// Terminal's "/ search" row.
    private var terminalSearch: some View {
        HStack(spacing: 0) {
            Button { onSearch(nil) } label: {
                HStack {
                    Text("/ search")
                    Spacer(minLength: 0)
                    Text("⌘K").accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .help("Search tabs, past conversations, projects and actions (⌘K)")
            .accessibilityLabel("Search")
            Button("Add Project", systemImage: "folder.badge.plus", action: onAddProject)
                .labelStyle(.iconOnly)
                .padding(.leading, 8.zoomed)
                .help("Add a project folder (⌘O)")
        }
        .buttonStyle(.plain)
        .font(Theme.Typeface.secondary)
        .foregroundStyle(Theme.Palette.textMuted)
        .padding(.horizontal, 12.zoomed)
        .frame(height: 34.zoomed)
        .overlay(alignment: .bottom) { Hairline(.horizontal) }
    }

    private var terminalSettings: some View {
        Button(action: onSettings) {
            HStack {
                Text("⚙ settings").foregroundStyle(Theme.Palette.textSecondary)
                Spacer(minLength: 0)
                Text("⌘,").foregroundStyle(Theme.Palette.textMuted).accessibilityHidden(true)
            }
            .font(Theme.Typeface.secondary)
            .padding(.horizontal, 12.zoomed)
            .frame(height: 34.zoomed)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) { Hairline(.horizontal) }
        .accessibilityLabel("Settings")
        .help("Settings (⌘,)")
    }

    private var sidePanel: some View {
        SidePanelView(store: store, panel: panel, onOpen: onNewSideTab,
                      besideButtons: panel.maximized && columns == .detailOnly, onClose: onCloseSide)
    }

    /// The tabs, level with the window's buttons. An open side panel has its own
    /// button to hide it.
    private var header: some View {
        HStack(spacing: 0) {
            if let project = store.selectedProject, !store.tabs(of: project).isEmpty {
                TabRow(store: store, project: project, onNewSession: onNewSession, onClose: onClose)
            } else {
                Spacer(minLength: 0)
            }
            if openInProject != nil {
                Button { openInShown.toggle() } label: {
                    // SF Symbols has no vertical ellipsis.
                    Image(systemName: "ellipsis").rotationEffect(.degrees(90))
                }
                .buttonStyle(IconButtonStyle(tint: Theme.Palette.textSecondary))
                .padding(.trailing, panel.shown ? Theme.Space.xs : Theme.Space.xxs)
                .help("Open the project in another app")
                .accessibilityLabel("Open In")
            }
            if !panel.shown {
                Button("Side Panel", systemImage: "sidebar.right") { panel.toggle(beside: store.selected) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(IconButtonStyle(tint: Theme.Palette.textSecondary))
                    .padding(.trailing, Theme.Space.sm)
                    .help("Show the side panel (⌘J)")
            }
        }
        // Without the sidebar, the window's buttons are here.
        .padding(.leading, columns == .detailOnly ? WindowHeader.buttonsWidth : 0)
        .modifier(WindowHeader())
    }

    /// None where there is no folder to open.
    private var openInProject: Project? {
        store.selectedProject.flatMap { store.isMissing($0) ? nil : $0 }
    }

    @ViewBuilder
    private var openInMenu: some View {
        if openInShown, !panel.maximized, let project = openInProject {
            ZStack(alignment: .topTrailing) {
                Color.black.opacity(0.001)
                    .contentShape(Rectangle())
                    .onTapGesture { openInShown = false }
                    .accessibilityHidden(true)
                OpenInMenu(folder: project.url) { openInShown = false }
                    .padding(.top, WindowHeader.height)
                    // Under the button, which the side panel's button may follow.
                    .padding(.trailing, panel.shown ? Theme.Space.xs : Theme.Space.sm + Theme.Space.xxs + 24.zoomed)
            }
        }
    }

    private func pastList(in project: Project, compact: Bool) -> PastList {
        PastList(past: past, store: store, project: project, compact: compact,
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
        ChatTabLayout(visible: panel.maximized ? nil : store.selected?.id) {
            // Every session view stays alive; only the selected one is visible.
            ForEach(store.sessions) { session in
                let selected = session.id == store.selected?.id
                Group {
                    if let setup = session.setup, !session.locked {
                        // Not started yet: the composer picks agent, model, effort.
                        NewSessionView(setup: setup, past: pastList(in: session.project, compact: false))
                    } else {
                        ChatView(chat: session.chat, agent: session.agent, choices: session.modelAndEffort, directory: session.project.path,
                                 draft: Bindable(session).chatDraft, attachments: Bindable(session).chatAttachments,
                                 skills: Bindable(session).chatSkills, suggestion: Bindable(session).suggestion,
                                 recalled: session.recalled != nil, onArrow: session.recall, onAttach: session.attach,
                                 onNewChat: { onNewChat(session) }, onUsage: { onUsage(session.agent) }, onMcp: onMcp, onTasks: onTasks,
                                 onSignIn: { onSignIn(session.agent) })
                    }
                }
                    .opacity(selected ? 1 : 0)
                    .allowsHitTesting(selected)
                    .disabled(!selected)
                    .accessibilityHidden(!selected)
                    .layoutValue(key: ChatTabID.self, value: session.id)
            }
            if store.selected == nil { emptyState }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var emptyState: some View {
        if let project = store.selectedProject {
            EmptyState(title: project.name, icon: "folder",
                       text: store.isMissing(project) ? project.missingText : "Open a chat in this project.") {
                PushButton(title: "New Chat (⌘N)", action: onNewSession).buttonStyle(.borderedProminent)
            }
        } else if Theme.isTerminal {
            NoProjectsPrompt(onAddProject: onAddProject)
        } else {
            EmptyState(title: "No projects", icon: "folder",
                       text: "Add a project folder to work in it with Claude or Codex.") {
                PushButton(title: "Add Project (⌘O)", action: onAddProject).buttonStyle(.borderedProminent)
            }
        }
    }
}

private struct ChatTabID: LayoutValueKey {
    static let defaultValue: UUID? = nil
}

/// Keep hidden tabs mounted at their last size so their transcripts and editors
/// don't reflow on every step of a window or divider drag.
private struct ChatTabLayout: Layout {
    let visible: UUID?

    func makeCache(subviews: Subviews) -> [UUID: CGSize] { [:] }

    func updateCache(_ cache: inout [UUID: CGSize], subviews: Subviews) {
        let ids = Set(subviews.compactMap { $0[ChatTabID.self] })
        cache = cache.filter { ids.contains($0.key) }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout [UUID: CGSize]) -> CGSize {
        if let width = proposal.width, width.isFinite, let height = proposal.height, height.isFinite {
            return CGSize(width: width, height: height)
        }
        let finite = ProposedViewSize(width: proposal.width.flatMap { $0.isFinite ? $0 : nil },
                                      height: proposal.height.flatMap { $0.isFinite ? $0 : nil })
        return subviews.first(where: { $0[ChatTabID.self] == visible })?.sizeThatFits(finite)
            ?? finite.replacingUnspecifiedDimensions()
    }

    // The defaults ask every subview, which lays out all the hidden transcripts
    // again on each tab switch: half a second in long chats.
    func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize,
                           subviews: Subviews, cache: inout [UUID: CGSize]) -> CGFloat? { nil }
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize,
                           subviews: Subviews, cache: inout [UUID: CGSize]) -> CGFloat? { nil }
    func spacing(subviews: Subviews, cache: inout [UUID: CGSize]) -> ViewSpacing { ViewSpacing() }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout [UUID: CGSize]) {
        for subview in subviews {
            var size = bounds.size
            if let id = subview[ChatTabID.self] {
                if id != visible, let previous = cache[id] { size = previous }
                cache[id] = size
            }
            let center = CGPoint(x: bounds.minX + size.width / 2, y: bounds.minY + size.height / 2)
            subview.place(at: center, anchor: .center, proposal: ProposedViewSize(size))
        }
    }
}

/// Figma's "Empty: No Projects", as a shell's answer to "ls projects".
private struct NoProjectsPrompt: View {
    let onAddProject: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(spacing: Theme.Space.xs) {
                PromptMark()
                Text("ls projects").font(Theme.font(14, .bold)).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("No projects").font(Theme.font(14, .bold)).accessibilityAddTraits(.isHeader)
                Text("Add a project folder to work in it with Claude or Codex.")
                    .font(Theme.font(14))
                    .foregroundStyle(Theme.Palette.textSecondary)
                Button("add project ⌘O", action: onAddProject)
                    .buttonStyle(AccountButtonStyle(agent: .fallback, height: 32, font: Theme.font(14, .bold)))
                    .accessibilityLabel("Add Project")
                    .padding(.top, 4.zoomed)
            }
            .padding(.leading, Theme.Space.md)
            // A prompt's cursor, not a field.
            HStack(spacing: Theme.Space.xs) {
                PromptMark()
                Rectangle().fill(Theme.Palette.textPrimary).frame(width: 8.zoomed, height: 16.zoomed)
            }
            .accessibilityHidden(true)
        }
        .foregroundStyle(Theme.Palette.textPrimary)
        .padding(.horizontal, Theme.Space.md)
        .padding(.vertical, Theme.Space.sm)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

extension Session {
    var accent: Color { agent.accent }
}

/// In a list row: the list no longer draws the system's grey selection, which
/// would show around the app's own.
private struct NoSystemSelection: NSViewRepresentable {
    final class Finder: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            var view = superview
            while let current = view, !(current is NSTableView) { view = current.superview }
            (view as? NSTableView)?.selectionHighlightStyle = .none
        }
    }

    func makeNSView(context: Context) -> Finder { Finder() }
    func updateNSView(_ view: Finder, context: Context) {}
}

/// A project in the sidebar, with what its tabs need from the user.
private struct ProjectItem: View {
    let project: Project
    let state: TabState?
    let missing: Bool
    let open: Bool

    var body: some View {
        if Theme.isTerminal { terminal } else { standard }
    }

    /// "▾ name" with its state at the right edge.
    private var terminal: some View {
        HStack(spacing: Theme.Space.xs) {
            Text("\(open ? "▾" : "▸") \(project.name)")
                .fontWeight(open ? .bold : .regular)
                .foregroundStyle(open ? Theme.Palette.textPrimary : Theme.Palette.textSecondary)
                .lineLimit(1)
                .accessibilityLabel(project.name)
            Spacer(minLength: 0)
            if missing {
                Text("? not found").foregroundStyle(Theme.Palette.warning).accessibilityLabel("Folder not found")
            } else if let state {
                StateLabel(state: state).fixedSize()
            }
        }
        .font(Theme.Typeface.secondary)
        .frame(minHeight: 26.zoomed - 8)
        .help(missing ? project.missingText : project.abbreviatedPath)
        .accessibilityElement(children: .combine)
    }

    private var standard: some View {
        HStack(spacing: Theme.Space.itemGap) {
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
        // Rows of 32 points; the list adds 8 of them, at every zoom.
        .frame(minHeight: 32.zoomed - 8)
        .help(missing ? project.missingText : project.abbreviatedPath)
        .accessibilityElement(children: .combine)
    }
}

/// The selected project's tabs, which share the width, and the button that opens
/// a new one.
struct TabRow: View {
    let store: SessionStore
    let project: Project
    let onNewSession: () -> Void
    let onClose: (Session) -> Void
    @State private var width: CGFloat = 0
    /// Of the tabs together.
    @State private var used: CGFloat = 0

    static var pinnedWidth: CGFloat { 52.zoomed }

    /// Equal widths that fill the strip, until the tabs would get too narrow and the strip scrolls.
    static func tabWidth(strip: CGFloat, count: Int) -> CGFloat {
        let gaps = Theme.Space.tabGap * CGFloat(count - 1)
        return max(min(140.zoomed, strip), (strip - gaps) / CGFloat(max(count, 1)))
    }

    var body: some View {
        let tabs = store.tabs(of: project)
        let pinned = tabs.filter(\.pinned).count
        // What the pinned tabs leave for the others.
        let rest = max(width - CGFloat(pinned) * (Self.pinnedWidth + Theme.Space.tabGap), min(140.zoomed, width))
        HStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: Theme.Space.tabGap) {
                        ForEach(Array(tabs.enumerated()), id: \.element.id) { index, session in
                            TabBox(number: index + 1, session: session, state: store.state(of: session), selected: session.id == store.selected?.id,
                                   onSelect: { store.select(session) }, onClose: { onClose(session) })
                                .frame(width: Theme.isTerminal ? nil
                                       : session.pinned ? Self.pinnedWidth : Self.tabWidth(strip: rest, count: tabs.count - pinned))
                                .id(session.id)
                        }
                    }
                    .frame(maxHeight: .infinity)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { used = $0 }
                }
                .scrollIndicators(.never)
                .frame(maxWidth: Theme.isTerminal ? used : nil)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .onChange(of: [store.selected?.id.uuidString, "\(Zoom.shared.percent) \(Theme.Space.tabGap)"], initial: true) {
                    // Once the new tab has its place.
                    DispatchQueue.main.async { if let id = store.selected?.id { proxy.scrollTo(id) } }
                }
                .task(id: width) {
                    // Coalesce resize steps before revealing a tab that moved out of view.
                    do { try await Task.sleep(for: .milliseconds(120)) } catch { return }
                    if let id = store.selected?.id { proxy.scrollTo(id) }
                }
            }
            .padding(.leading, Theme.isTerminal ? 0 : Theme.Space.sm)
            Button("New Tab", systemImage: "plus", action: onNewSession)
                .labelStyle(.iconOnly)
                .buttonStyle(IconButtonStyle(tint: Theme.Palette.textSecondary))
                .padding(.horizontal, Theme.Space.xs)
                .help("New chat (⌘N)")
            if Theme.isTerminal { Spacer(minLength: 0) }
        }
        .frame(height: WindowHeader.height)
    }
}

/// Figma's "Tab": the logo in the account's colour, the title, and once
/// started what the agent is doing.
struct TabBox: View {
    let number: Int
    let session: Session
    let state: TabState
    let selected: Bool
    let onSelect: () -> Void
    let onClose: () -> Void
    @State private var hovered = false

    private var dimmed: Bool { state == .stopped && !selected }
    private var fill: Color {
        selected ? Theme.Palette.selection : hovered ? Theme.Palette.hover : Theme.Palette.elevated
    }
    private var border: Color {
        session.accent.opacity(selected ? 1 : Theme.Tint.tabBorder)
    }

    var body: some View {
        if Theme.isTerminal { terminal } else { standard }
    }

    /// Terminal's "1 ✱ title !": as wide as its text, filled when selected.
    private var terminal: some View {
        let ink = selected ? session.agent.onAccent : Theme.Palette.textSecondary
        let mark = Text(state.symbol).foregroundStyle(selected ? ink
            : state == .finished ? Theme.Palette.success : state == .working ? Theme.Palette.focus : statusColour)
        return HStack(spacing: 8.zoomed) {
            Button(action: onSelect) {
                HStack(spacing: 0) {
                    Text("\(number) \(session.agent.provider == .codex ? "❯" : "✱")")
                    if !session.pinned {
                        Text(" ")
                        Text(session.title).lineLimit(1).truncationMode(.tail).frame(maxWidth: 180.zoomed).fixedSize(horizontal: true, vertical: false)
                    }
                    if state != .idle { Text(" "); mark }
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .help("\(session.title)\n\(session.agent.label) · \(session.choices)")
            .accessibilityLabel("Tab \(number), \(Self.spokenLabel(session, state))")
            .accessibilityAddTraits(selected ? .isSelected : [])
            // Figma has no close mark; it shows under the pointer.
            if hovered, !session.pinned {
                Button(action: onClose) { Image(systemName: "xmark").font(Theme.font(10)) }
                    .accessibilityLabel("Close Tab")
                    .help(selected ? "Close Tab (⌘W)" : "Close Tab")
            }
        }
        .buttonStyle(.plain)
        .font(selected ? Theme.Typeface.secondary.weight(.bold) : Theme.Typeface.secondary)
        .foregroundStyle(ink)
        .padding(.horizontal, 12.zoomed)
        .frame(height: WindowHeader.height - 1)
        .background(selected ? session.accent : hovered ? Theme.Palette.hover : Theme.Palette.sidebarBackground)
        .overlay(alignment: .trailing) { Hairline(.vertical) }
        .overlay(MiddleClick(action: middleClick))
        .onHover { hovered = $0 }
        .accessibilityAction(named: "Close Tab", onClose)
        .contextMenu { menu }
    }

    private var standard: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control)
        return HStack(spacing: 0) {
            Button(action: onSelect) {
                HStack(spacing: session.pinned ? Theme.Space.xxs : Theme.Space.itemGap) {
                    icon.frame(width: 14.zoomed, height: 14.zoomed)
                    if session.pinned { status(word: false) } else { content }
                }
                .padding(.leading, session.pinned ? 0 : Theme.Space.sm)
                .padding(.trailing, session.pinned ? 0 : Theme.Space.xs)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: session.pinned ? .center : .leading)
                .contentShape(Rectangle())
            }
            .help("\(session.title)\n\(session.agent.label) · \(session.choices)")
            .accessibilityLabel(Self.spokenLabel(session, state))
            .accessibilityAddTraits(selected ? .isSelected : [])
            if !session.pinned {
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
        }
        .buttonStyle(.plain)
        .frame(height: 32.zoomed)
        .background(fill, in: shape)
        .overlay(shape.strokeBorder(border))
        .overlay(MiddleClick(action: middleClick))
        .onHover { hovered = $0 }
        .contextMenu { menu }
    }

    /// Not a chat that has not started, which has nothing to keep.
    @ViewBuilder
    private var menu: some View {
        if session.pinned {
            Button("Unpin Tab") { session.pinned = false }
        } else if !session.isNew {
            Button("Pin Tab") { session.pinned = true }
        }
        Button("Close Tab", action: onClose)
    }

    private func middleClick() {
        if !session.pinned { onClose() }
    }

    private var icon: some View {
        BrandGlyph(mark: session.agent.mark, color: session.accent, size: 14).opacity(dimmed ? 0.6 : 1)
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
        if !session.isNew, state != .idle {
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
        // Without a message, the account is the title.
        let account = session.title == session.agent.label ? [] : [session.agent.label]
        return ([session.title, state.rawValue] + account + (session.pinned ? ["Pinned"] : [])).joined(separator: ", ")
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
            if Theme.isTerminal {
                Text(state.symbol).accessibilityHidden(true)
            } else {
                StateIcon(state: state)
            }
            Text(Theme.isTerminal ? state.rawValue.lowercased() : state.rawValue)
                .lineLimit(1).fontWeight(state == .needsYou ? .semibold : .regular)
                .accessibilityLabel(state.rawValue)
        }
        .foregroundStyle(state == .needsYou ? Theme.Palette.warning
                         : state == .finished ? Theme.Palette.success
                         : state == .working && Theme.isTerminal ? Theme.Palette.focus : Theme.Palette.textSecondary)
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
                    ForEach(Array(setup.agentChoices.prefix(9).enumerated()), id: \.offset) { index, agent in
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
