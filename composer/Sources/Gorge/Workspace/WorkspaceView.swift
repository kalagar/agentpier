import SwiftUI

struct WorkspaceView: View {
    @Bindable var store: SessionStore
    @Bindable var panel: SidePanel
    let past: PastConversations
    let auth: AuthModel
    let onAddProject: () -> Void
    let onRemoveProject: (Project) -> Void
    let onNewSession: () -> Void
    let onNewSideTab: (SideTab.Kind) -> Void
    let onClose: (Session) -> Void
    let onCloseSide: (SideTab, Session) -> Void
    let onNewChat: (Session) -> Void
    var onFork: (Session, ChatItem) -> Void = { _, _ in }
    let onOpenPast: (PastConversation, Project) -> Void
    /// With a project: only its past conversations.
    let onSearch: (Project?) -> Void
    @Environment(\.colorScheme) private var colorScheme
    let onSettings: () -> Void
    var onUsage: (AgentID) -> Void = { _ in }
    var onSignIn: (AgentID) -> Void = { _ in }
    var onMcp: () -> Void = {}
    var onTasks: () -> Void = {}
    var onSplit: (Session, SplitChoice) -> Void = { _, _ in }
    var onIncoming: (Session, _ start: Bool) -> Void = { _, _ in }
    /// Only the chat's own minimum limits the columns. AppKit crashes with infinity.
    private static let anyWidth: CGFloat = 10_000
    @FocusState private var focusedPast: String?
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
        // A branch can change in any terminal.
        // ponytail: asks git every 3 s; watch the repository's HEAD if that costs too much.
        .task(id: store.selected?.folder ?? store.selectedPath) {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                if NSApp.isActive, let path = store.selected?.folder ?? store.selectedPath { FolderStatus.shared.readGit(path, poll: true) }
            }
        }
        // With less, the sidebar and the side panel would run out of the window.
        .frame(minWidth: panel.shown ? 900 : 640, minHeight: 540)
    }

    /// What makes the branch and the limit worth reading again.
    private var statusKey: [String] {
        let chat = store.selected
        return [chat?.id.uuidString ?? "", chat?.folder ?? store.selectedPath ?? "", chat.map { "\($0.agent)" } ?? "",
                // Also a tab behind, which works in the same folder.
                store.sessions.filter { $0.project.path == store.selectedPath }.map { $0.chat.busy ? "1" : "0" }.joined(),
                "\(Theme.isTerminal)"]
    }

    private func readStatus() {
        if let path = store.selected?.folder ?? store.selectedPath { FolderStatus.shared.readGit(path) }
        // Only the status bar shows it.
        if Theme.isTerminal, let agent = store.selected?.agent { FolderStatus.shared.readUsage(agent) }
    }

    private var split: some View {
        NavigationSplitView(columnVisibility: $columns) {
            VStack(spacing: 0) {
                if Theme.isTerminal {
                    terminalSearch
                } else {
                    // The artwork is dark only: on a light sidebar it is a grey smudge.
                    if Theme.isFoobar {
                        foobarLogo
                    } else if colorScheme == .dark, let banner = Self.banner {
                        sidebarBanner(banner)
                    }
                    searchButton.padding(.top, Theme.Space.sm)
                }
                if !Theme.isTerminal { projectsHeader }
                if store.projects.isEmpty {
                    if Theme.isTerminal { terminalNoProjects } else { noProjectsYet }
                }
                List(selection: Binding(get: { store.selectedPath },
                                        set: { if let path = $0 { store.select(path: path) } })) {
                    ForEach(store.projects) { project in
                        ProjectItem(project: project, state: store.urgentState(of: project),
                                    missing: store.isMissing(project),
                                    open: project.path == store.selectedPath,
                                    colour: store.colours[project.path],
                                    onOpen: { store.select(path: project.path) },
                                    onNewChat: {
                                        store.select(path: project.path)
                                        onNewSession()
                                    }, menu: { projectMenu(project) })
                            .contextMenu { projectMenu(project) }
                            .listRowBackground(RoundedRectangle(cornerRadius: Theme.Radius.row)
                                .fill(project.path == store.selectedPath ? Theme.Palette.selection : .clear)
                                .overlay(alignment: .leading) {
                                    if project.path == store.selectedPath, let brand = Theme.brandFill {
                                        Capsule().fill(brand).frame(width: 3).padding(.vertical, 4)
                                    }
                                }
                                .padding(.horizontal, Theme.isTerminal ? 0 : 10)
                                .background(NoSystemSelection()))
                        if project.path == store.selectedPath {
                            pastList(in: project).selectionDisabled()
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
            // The banner starts at the window's top edge.
            .ignoresSafeArea(.container, edges: Theme.isFoobar || (!Theme.isTerminal && colorScheme == .dark) ? .top : [])
            .modifier(PaneFrame(title: "projects"))
            .modifier(FirstFolderDrop(store: store))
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
            .modifier(FirstFolderDrop(store: store))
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
        .overlay(alignment: .top) {
            if Theme.isFoobar {
                Theme.foobarGradient.frame(height: 3).ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        // A folder may have been moved, deleted or put back in Finder.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.folderChecks += 1
            past.refresh(store.selectedProject)
        }
        .onChange(of: store.selectedPath, initial: true) { past.refresh(store.selectedProject) }
    }

    private var chatTitle: String {
        guard let chat = store.selected else { return "gorge" }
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

    private var noProjectsYet: some View {
        Text("No projects yet")
            .font(Theme.Typeface.control)
            .foregroundStyle(Theme.Palette.textMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.Space.md)
            .padding(.top, 14.zoomed)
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
            // First Run has nothing to show beside it.
            if !panel.shown, Theme.isTerminal || !store.projects.isEmpty {
                Button("Side Panel", systemImage: "sidebar.right") { panel.toggle(beside: store.selected) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(IconButtonStyle(tint: Theme.Palette.textSecondary))
                    .padding(.trailing, Theme.Space.sm)
                    .help("Show the side panel (⌘J)")
            }
        }
        // Without the sidebar, the window's buttons are here.
        .padding(.leading, columns == .detailOnly ? WindowHeader.buttonsWidth : 0)
        .modifier(WindowHeader(line: Theme.isTerminal || !store.projects.isEmpty))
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

    private func pastList(in project: Project) -> PastList {
        PastList(past: past, store: store, project: project, compact: true,
                 focus: $focusedPast,
                 onOpen: { onOpenPast($0, project) }, onShowAll: { onSearch(project) })
    }

    @ViewBuilder
    private func projectMenu(_ project: Project) -> some View {
        Picker("Folder Color", selection: Binding(get: { store.colours[project.path] },
                                                  set: { store.colour(project, $0) })) {
            Text("Default").tag(AccountColour?.none)
            ForEach(AccountColour.allCases) { colour in
                Label { Text(colour.name) } icon: { Image(nsImage: colour.swatch) }
                    .labelStyle(.titleAndIcon)
                    .tag(Optional(colour))
            }
        }
        .pickerStyle(.menu)
        Button("Remove Project…") { onRemoveProject(project) }
    }

    private static let banner = Bundle.main.image(forResource: "Banner")

    /// The brand's inline logo, white on dark and black on light, under the window's buttons.
    @ViewBuilder private var foobarLogo: some View {
        if let logo = Bundle.main.image(forResource: colorScheme == .dark ? "fA-logo-inline_white" : "fA-logo-inline_black") {
            Image(nsImage: logo).resizable().scaledToFit()
                .frame(maxWidth: 180.zoomed)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.Space.md)
                .padding(.top, 48)
                .accessibilityLabel("foobar Agency")
        }
    }

    /// Flush with the top and left, under the window's buttons. The other two edges fade
    /// into the sidebar, and the search field lies over the lower fade.
    private func sidebarBanner(_ image: NSImage) -> some View {
        // Not zoomed: the window's buttons, which the wordmark must clear, are not either.
        Color.clear
            .frame(height: 112)
            .overlay(alignment: .leading) { Image(nsImage: image).resizable().scaledToFill() }
            .clipped()
            .mask {
                LinearGradient(stops: [.init(color: .black, location: 0.6), .init(color: .clear, location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.75), .init(color: .clear, location: 1)],
                                         startPoint: .leading, endPoint: .trailing))
            }
            .padding(.bottom, -24)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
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
            // Always there, or the tabs' pages would be lost.
            TabDeck(ids: store.sessions.map(\.id), shown: panel.maximized ? [] : store.shown.map(\.id),
                    focused: store.selected?.id, onFocus: { id in
                if let session = store.sessions.first(where: { $0.id == id }) { store.select(session) }
            }) { id in
                if let session = store.sessions.first(where: { $0.id == id }) {
                    SessionPage(workspace: self, session: session)
                }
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
            FirstRunView(auth: auth, onAddProject: onAddProject, onSignIn: onSignIn)
        }
    }
}

/// What a tab shows.
private struct SessionPage: View {
    let workspace: WorkspaceView
    let session: Session
    @FocusState private var focusedContinue: String?

    var body: some View {
        if let pair = workspace.store.pair(of: session) {
            VStack(spacing: 0) {
                PaneHeader(store: workspace.store, session: session, isLeft: pair[0] === session,
                           onSplit: workspace.onSplit, onClose: workspace.onClose)
                page
            }
            .overlay(alignment: .leading) { if pair[0] !== session { Hairline(.vertical) } }
        } else {
            // In the corner, so that the tabs keep their room.
            page.overlay(alignment: .topTrailing) {
                SplitMenu(store: workspace.store, session: session, onSplit: workspace.onSplit)
                    .padding(Theme.Space.xs)
            }
        }
    }

    @ViewBuilder private var page: some View {
        if let setup = session.setup, !session.locked {
            // Not started yet: the composer picks agent, model, effort.
            NewSessionView(setup: setup, past: PastList(
                past: workspace.past, store: workspace.store, project: session.project, compact: false,
                focus: $focusedContinue, onOpen: { workspace.onOpenPast($0, session.project) },
                onShowAll: { workspace.onSearch(session.project) }))
                .safeAreaInset(edge: .bottom) {
                    if let incoming = session.incoming {
                        IncomingCard(incoming: incoming, agent: session.agent, busy: false, keys: false) { workspace.onIncoming(session, $0) }
                            .padding(Theme.Space.md)
                    }
                }
        } else {
            ChatView(chat: session.chat, agent: session.agent, choices: session.modelAndEffort, directory: session.folder, voice: session.voice, switcher: session.folderActions,
                     draft: Bindable(session).chatDraft, attachments: Bindable(session).chatAttachments,
                     skills: Bindable(session).chatSkills, suggestion: Bindable(session).suggestion,
                     recalled: session.recalled != nil, onArrow: session.recall, onAttach: session.attach,
                     onNewChat: { workspace.onNewChat(session) }, onUsage: { workspace.onUsage(session.agent) },
                     onMcp: workspace.onMcp, onTasks: workspace.onTasks, onSignIn: { workspace.onSignIn(session.agent) },
                     onFork: { workspace.onFork(session, $0) },
                     incoming: session.incoming, onIncoming: { workspace.onIncoming(session, $0) })
                .modifier(Arrival(active: session.forkedFrom != nil))
        }
    }
}

/// A forked chat slides in the first time it shows.
private struct Arrival: ViewModifier {
    let active: Bool
    @State private var arrived = false

    func body(content: Content) -> some View {
        content
            .opacity(!active || arrived ? 1 : 0)
            .offset(x: !active || arrived ? 0 : 40)
            .onAppear { if active { withMotion(.easeOut(duration: 0.3)) { arrived = true } } }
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
private struct ProjectItem<Options: View>: View {
    let project: Project
    let state: TabState?
    let missing: Bool
    let open: Bool
    let colour: AccountColour?
    let onOpen: () -> Void
    let onNewChat: () -> Void
    @ViewBuilder let menu: () -> Options

    var body: some View {
        if Theme.isTerminal { terminal } else { standard }
    }

    /// "▾ name" with its state at the right edge.
    private var terminal: some View {
        HStack(spacing: Theme.Space.xs) {
            Text("\(Text(open ? "▾" : "▸").foregroundStyle(colour?.color ?? ink)) \(project.name)")
                .fontWeight(open ? .bold : .regular)
                .foregroundStyle(ink)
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
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded(onOpen))
    }

    private var ink: Color { open ? Theme.Palette.textPrimary : Theme.Palette.textSecondary }

    private var standard: some View {
        HStack(spacing: Theme.Space.xxs) {
            label
            Spacer(minLength: 0)
            Menu(content: menu) { Image(systemName: "slider.horizontal.3") }
                .menuStyle(.button)
                .buttonStyle(IconButtonStyle())
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Project options")
                .accessibilityLabel("Options for \(project.name)")
            Button("New Chat", systemImage: "square.and.pencil", action: onNewChat)
                .labelStyle(.iconOnly)
                .buttonStyle(IconButtonStyle())
                .disabled(missing)
                .help("New chat in \(project.name)")
                .accessibilityLabel("New Chat in \(project.name)")
        }
        // Rows of 32 points; the list adds 8 of them, at every zoom.
        .frame(minHeight: 32.zoomed - 8)
    }

    private var label: some View {
        HStack(spacing: Theme.Space.itemGap) {
            Image(systemName: missing ? "questionmark.folder" : colour == nil ? "folder" : "folder.fill")
                .font(Theme.Typeface.standard)
                .foregroundStyle(colour?.color ?? Theme.Palette.textSecondary)
            VStack(alignment: .leading, spacing: 1.zoomed) {
                HStack(spacing: Theme.Space.xxs) {
                    Text(project.name.directed).font(Theme.Typeface.standard).lineLimit(1).foregroundStyle(Theme.Palette.textPrimary)
                    Image(systemName: open ? "chevron.down" : "chevron.right")
                        .font(Theme.font(9, .semibold))
                        .foregroundStyle(Theme.Palette.textMuted)
                        .accessibilityHidden(true)
                }
                Group {
                    if missing { Text("Folder not found").foregroundStyle(Theme.Palette.warning) }
                    if let state { StateLabel(state: state) }
                }
                .font(Theme.Typeface.caption)
            }
        }
        .help(missing ? project.missingText : project.abbreviatedPath)
        .accessibilityElement(children: .combine)
        // The list's own selection misses clicks on a row with a folder colour.
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded(onOpen))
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
        // Keeps the outer tabs' borders off the scroll view's clip, which cuts them.
        let inset: CGFloat = Theme.isTerminal ? 0 : 1
        let strip = max(width - 2 * inset, 0)
        // What the pinned tabs leave for the others.
        let rest = max(strip - CGFloat(pinned) * (Self.pinnedWidth + Theme.Space.tabGap), min(140.zoomed, strip))
        HStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: Theme.Space.tabGap) {
                        let groups = tabs.reduce(into: [[Session]]()) { groups, tab in
                            if let first = groups.last?.first, store.partner(of: first) === tab { groups[groups.count - 1].append(tab) }
                            else { groups.append([tab]) }
                        }
                        ForEach(groups, id: \.first!.id) { group in
                            HStack(spacing: 0) {
                                ForEach(group) { session in
                                    if session !== group.first { Rectangle().fill(Theme.Palette.border).frame(width: 1, height: 18.zoomed) }
                                    TabBox(number: (tabs.firstIndex { $0 === session } ?? 0) + 1, session: session,
                                           state: store.state(of: session), selected: session.id == store.selected?.id,
                                           grouped: group.count > 1,
                                           onSelect: { store.select(session) }, onClose: { onClose(session) })
                                        .frame(width: Theme.isTerminal ? nil
                                               : session.pinned ? Self.pinnedWidth : Self.tabWidth(strip: rest, count: tabs.count - pinned))
                                        .id(session.id)
                                }
                            }
                            .background { if group.count > 1 { PairOutline(group: group, selected: group.contains { $0 === store.selected }) } }
                            .transition(.scale(scale: 0.6, anchor: .leading).combined(with: .opacity))
                        }
                    }
                    .motion(value: tabs.map(\.id))
                    .padding(.horizontal, inset)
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

/// The one tab of two chats, shaded from the left account's colour to the right's.
private struct PairOutline: View {
    let group: [Session]
    let selected: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.isTerminal ? 0 : Theme.Radius.control)
        let colours = LinearGradient(colors: group.map(\.accent), startPoint: .leading, endPoint: .trailing)
        shape.fill(colours.opacity(0.16))
            .overlay(shape.strokeBorder(colours.opacity(selected ? 1 : Theme.Tint.tabBorder)))
            .frame(height: Theme.isTerminal ? nil : 32.zoomed)
    }
}

/// Figma's "Tab": the logo in the account's colour, the title, and once
/// started what the agent is doing.
struct TabBox: View {
    let number: Int
    let session: Session
    let state: TabState
    let selected: Bool
    /// One half of a pair's tab, which draws the outline.
    var grouped = false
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
                        Text(session.title.directed).lineLimit(1).truncationMode(.tail).frame(maxWidth: 180.zoomed).fixedSize(horizontal: true, vertical: false)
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
        .background(grouped ? (selected ? Theme.Palette.selection.opacity(0.5) : .clear) : fill, in: shape)
        .overlay(shape.strokeBorder(grouped ? .clear : border))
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
        Text(session.title.directed)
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
struct NewSessionView: View {
    @Environment(\.paneFocused) private var focused
    @Bindable var setup: ComposerModel
    var past: PastList?

    var body: some View {
        ComposerView(model: setup, past: past)
            .background {
                Group {
                    Button("Model") { setup.toggle(.model) }.keyboardShortcut("m", modifiers: [.command, .shift])
                    Button("Effort") { setup.toggle(.effort) }.keyboardShortcut("e", modifiers: [.command, .shift])
                    ForEach(Array(setup.agentChoices.prefix(9).enumerated()), id: \.offset) { index, agent in
                        Button(agent.label) { setup.selectAgent(agent) }
                            .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                    }
                }
                .disabled(!focused)
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
    }
}
