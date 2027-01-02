import AppKit
import Observation
import SwiftUI

/// The state of the right side panel that all chats share.
@MainActor
@Observable
final class SidePanel {
    static let minWidth: CGFloat = 280
    var shown = false {
        willSet { if shown, !newValue { keepWidth() } }
        didSet { if !shown { maximized = false } }
    }
    /// The panel covers the chat. Selecting a chat brings the chat back.
    var maximized = false {
        willSet { if !maximized, newValue { keepWidth() } }
    }
    /// The width to come back with. SwiftUI does not always remember it.
    private(set) var width: CGFloat?
    /// What to save when the app quits. Nil if the panel was never open.
    var latestWidth: CGFloat? { shown && !maximized && currentWidth >= Self.minWidth ? currentWidth : width }
    /// Of the column beside the chat, as last laid out.
    @ObservationIgnored var currentWidth: CGFloat = 0
    /// The tab that takes the keyboard once it is on screen. Selecting a
    /// chat never sets it, so typing does not end up in a shell.
    @ObservationIgnored private var focusing: UUID?
    /// The row of tabs or its menu has the keyboard.
    @ObservationIgnored var rowFocused = false
    /// The tab with the focus ring, which need not be the one in front.
    @ObservationIgnored var ringed: UUID?
    /// The tab without a terminal whose content has the keyboard.
    @ObservationIgnored var focusedContent: UUID?
    /// Counts the times that such a tab was asked to take the keyboard.
    private(set) var focusRequests = 0

    init(width: Double? = nil) { self.width = width.map { max(Self.minWidth, $0) } }

    private func keepWidth() { width = latestWidth }

    func toggle(beside chat: Session?) {
        shown.toggle()
        // Only a terminal is for typing.
        if shown, let tab = chat?.sideTab, tab.kind == .terminal { focus(tab) }
    }

    /// The content moves to another place, so its keyboard has to be given again.
    func toggleMaximized(beside chat: Session?) {
        maximized.toggle()
        guard let tab = chat?.sideTab, tab.works else { return }
        focusing = tab.id
        focusRequests += 1
    }

    func focus(_ tab: SideTab) {
        if tab.kind != .terminal {
            focusing = tab.id
            focusRequests += 1
        } else if let view = tab.shell?.view, let window = view.window {
            window.makeFirstResponder(view)
        } else {
            // Without a shell nothing takes it, and it would move the cursor later.
            focusing = tab.shell == nil ? nil : tab.id
        }
    }

    /// True once for the tab that should get the keyboard.
    func takesFocus(_ tab: SideTab) -> Bool {
        guard focusing == tab.id else { return false }
        focusing = nil
        return true
    }

    /// The tab that ⌘W means, or nil where it means the chat.
    func keyboardTab(of chat: Session) -> SideTab? {
        guard shown else { return nil }
        if rowFocused { return chat.sideTabs.first { $0.id == ringed } ?? chat.sideTab }
        if let tab = chat.sideTab, tab.id == focusedContent { return tab }
        // The chat is out of sight, so it cannot be meant.
        if maximized { return chat.sideTab }
        guard let tab = chat.sideTab, tab.contentView?.hasKeyboard == true else { return nil }
        return tab
    }
}

/// A tab beside a chat. A terminal's shell and a browser's page live here rather
/// than in the views, so they stay as they are while they are not shown.
@MainActor
@Observable
final class SideTab: Identifiable {
    /// The types in the order of the menu. The raw value is saved.
    enum Kind: String, CaseIterable {
        case sideChat, terminal, tasks, changes, browser, mcp

        var title: String {
            switch self {
            case .sideChat: "Side Chat"
            case .terminal: "Terminal"
            case .tasks: "Background Tasks"
            case .changes: "Changes"
            case .browser: "Browser"
            case .mcp: "MCP Servers"
            }
        }
        var icon: String {
            switch self {
            case .sideChat: "bubble.left"
            case .terminal: "terminal"
            case .tasks: "list.bullet.rectangle"
            case .changes: "plus.forwardslash.minus"
            case .browser: "globe"
            case .mcp: "server.rack"
            }
        }
        var shortcut: String? { self == .terminal ? "⌘T" : nil }
    }

    let id: UUID
    let kind: Kind
    let project: Project
    /// The browser tab that was opened for the chat's agent. It uses no other.
    let forAgent: Bool
    /// In a changes tab. Never saved.
    var selectedFile: String?
    /// Nil in other tabs, and while the project folder is missing.
    private(set) var shell: TerminalProcess?
    /// In a browser tab.
    let page: BrowserPage?
    /// In a changes tab.
    let diffPage: DiffPage?
    /// In a side chat tab.
    let sideChat: SideChat?
    /// Tells the side chats of one chat apart.
    let number: Int
    /// The program in front, unless the shell waits for a command. Never saved.
    private var program: String?
    /// The shell ended by itself, for example with `exit`.
    @ObservationIgnored var onEnd: (() -> Void)?

    private static let shellName =
        ((ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh") as NSString).lastPathComponent

    init(id: UUID = UUID(), _ kind: Kind = .terminal, in project: Project, address: String? = nil,
         sideChat: (chat: SideChat, number: Int)? = nil, forAgent: Bool = false) {
        self.id = id
        self.kind = kind
        self.project = project
        self.forAgent = forAgent
        page = kind == .browser ? BrowserPage(address: address) : nil
        diffPage = kind == .changes ? DiffPage() : nil
        self.sideChat = sideChat?.chat
        number = sideChat?.number ?? 1
        openShell()
    }

    var name: String {
        switch kind {
        // Never the question, which must not be saved.
        case .sideChat: number == 1 ? "Side chat" : "Side chat \(number)"
        case .terminal: program ?? Self.shellName
        case .tasks: "Tasks"
        case .changes: kind.title
        case .browser: page?.name ?? kind.title
        case .mcp: "MCP"
        }
    }
    /// With the type, unless that is the name.
    var spokenName: String { name == kind.title || kind == .sideChat ? name : "\(kind.title), \(name)" }
    var saved: SavedSideTab { SavedSideTab(id: id, type: kind.rawValue, address: page?.savedAddress, agent: forAgent ? true : nil) }
    /// Takes the keyboard without SwiftUI knowing.
    var contentView: NSView? { shell?.view ?? (page?.opened == true ? page?.view : nil) ?? (diffPage?.shown == true ? diffPage?.view : nil) }
    /// False for a terminal without a folder.
    var works: Bool { kind != .terminal || shell != nil }

    func openShell() {
        guard kind == .terminal, shell == nil else { return }
        shell = TerminalProcess.shell(in: project, fontSize: 12)
        shell?.onExit = { [weak self] _ in self?.onEnd?() }
    }

    func updateName() {
        let current = shell?.jobs.first { $0.inFront }?.name
        if current != program { program = current }
    }

    func stop() {
        onEnd = nil
        shell?.stop()
        page?.stop()
        sideChat?.stop()
    }
}

extension Session {
    /// The menu dims what this chat does not offer yet.
    func offers(_ kind: SideTab.Kind) -> Bool {
        switch kind {
        case .sideChat: hasMessages && !agent.provider.speaksACP
        // Copilot's come with its own epic.
        case .mcp: !agent.provider.speaksACP
        default: true
        }
    }

    /// With the number after the highest one in the row.
    func newSideChat() -> (chat: SideChat, number: Int) {
        let numbers = sideTabs.filter { $0.kind == .sideChat }.map(\.number)
        let chat = SideChat { [weak self] question, past in
            guard let self else { throw CancellationError() }
            return try await askAside(question, past)
        }
        return (chat, (numbers.max() ?? 0) + 1)
    }
}

/// The selected chat's own row of tabs, and the content of the one in front.
struct SidePanelView: View {
    let store: SessionStore
    let panel: SidePanel
    let onOpen: (SideTab.Kind) -> Void
    /// The window's buttons are above the panel.
    var besideButtons = false
    let onClose: (SideTab, Session) -> Void
    @State private var menuShown = false

    var body: some View {
        VStack(spacing: 0) {
            // Terminal's tabs are inside the pane, below the window's header row.
            if Theme.isTerminal { Color.clear.modifier(WindowHeader()) }
            panes.modifier(PaneFrame(title: store.selected?.sideTab?.name.lowercased() ?? "side panel"))
        }
        .background(Theme.isTerminal ? Theme.Palette.sidebarBackground : Theme.Palette.windowBackground)
        .overlay {
            if menuShown {
                ZStack(alignment: .topTrailing) {
                    Color.black.opacity(0.001)
                        .contentShape(Rectangle())
                        .onTapGesture { menuShown = false }
                        .accessibilityHidden(true)
                    SideTabMenu(panel: panel, chat: store.selected, onOpen: onOpen) { menuShown = false }
                        .padding(.top, Theme.isTerminal ? WindowHeader.height + 46.zoomed : WindowHeader.height)
                        .padding(.horizontal, 10.zoomed)
                }
            }
        }
        .onChange(of: store.selected?.id) { menuShown = false }
    }

    private var panes: some View {
        VStack(spacing: 0) {
            SideTabRow(
                panel: panel, chat: store.selected, canOpen: store.selectedProject != nil,
                menuShown: $menuShown, onMaximize: maximize, onClose: onClose)
                .padding(.leading, besideButtons && !Theme.isTerminal ? WindowHeader.buttonsWidth : 0)
                .modifier(SideTabStrip())
            if store.selectedProject == nil {
                EmptyState(
                    title: "No project", icon: "folder",
                    text: "Select a project to open a tab."
                ) { EmptyView() }
            } else if let chat = store.selected, let tab = chat.sideTab {
                Group {
                    switch tab.kind {
                    case .sideChat:
                        if let sideChat = tab.sideChat { SideChatView(tab: tab, chat: sideChat, agent: chat.agent, panel: panel, directory: chat.folder) }
                    case .terminal:
                        SideTerminal(tab: tab, panel: panel, missing: store.isMissing(tab.project)) {
                            store.folderChecks += 1
                        }
                    case .tasks:
                        TasksView(chat: chat.chat, folder: chat.folder)
                    case .changes:
                        ChangesView(tab: tab, chat: chat, panel: panel)
                    case .browser:
                        if let page = tab.page { BrowserView(tab: tab, page: page, panel: panel) }
                    case .mcp:
                        McpView(store: store, chat: chat)
                    }
                }
                .id(tab.id)
            } else {
                VStack(spacing: Theme.Space.sm) {
                    Text(store.selected == nil ? "Open beside a new chat" : "Open beside this chat")
                        .font(Theme.Typeface.heading)
                        .foregroundStyle(Theme.Palette.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    SideTabTypes(chat: store.selected, onOpen: onOpen).frame(maxWidth: 220.zoomed)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func maximize() {
        store.onLeave?() // Or typing would go on in the hidden chat.
        panel.toggleMaximized(beside: store.selected)
    }
}

/// The window's header row, or in Terminal a plain row inside the pane.
private struct SideTabStrip: ViewModifier {
    func body(content: Content) -> some View {
        if Theme.isTerminal {
            content.frame(height: 34.zoomed).overlay(alignment: .bottom) { Hairline(.horizontal) }
        } else {
            content.modifier(WindowHeader())
        }
    }
}

// MARK: Tabs

private struct SideTabRow: View {
    let panel: SidePanel
    let chat: Session?
    let canOpen: Bool
    @Binding var menuShown: Bool
    let onMaximize: () -> Void
    let onClose: (SideTab, Session) -> Void
    @FocusState private var focused: UUID?
    /// Whether tabs are hidden to the left and to the right.
    @State private var hidden = [false, false]
    @State private var width: CGFloat = 0

    var body: some View {
        HStack(spacing: 2.zoomed) {
            tabs
            Button("New Side Panel Tab", systemImage: "plus") { menuShown.toggle() }
                .help("Open a tab beside the chat")
                .disabled(!canOpen)
            Button(panel.maximized ? "Restore Side Panel" : "Maximize Side Panel",
                   systemImage: panel.maximized ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                   action: onMaximize)
                .help(panel.maximized ? "Show the chat again" : "Cover the chat with the side panel")
            Button("Hide Side Panel", systemImage: "sidebar.right") { panel.toggle(beside: chat) }
                .help("Hide the side panel (⌘J)")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(IconButtonStyle(tint: Theme.Palette.textSecondary))
        .padding(.trailing, Theme.Space.xs)
        // Programs start and end without telling anyone.
        .task(id: chat?.id) {
            while !Task.isCancelled {
                chat?.sideTabs.forEach { $0.updateName() }
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .onChange(of: focused) {
            panel.rowFocused = focused != nil
            panel.ringed = focused
        }
        .onDisappear { panel.rowFocused = false }
    }

    private var tabs: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: Theme.Space.tabGap) {
                    ForEach(chat?.sideTabs ?? []) { tab in
                        SideTabBox(
                            tab: tab, selected: tab.id == chat?.sideTab?.id,
                            accent: chat?.accent ?? Theme.Palette.focus,
                            focused: tab.id == focused,
                            onSelect: {
                                chat?.select(tab)
                                panel.focus(tab)
                            },
                            onClose: { if let chat { onClose(tab, chat) } }
                        )
                        .focusable()
                        .focusEffectDisabled()
                        .focused($focused, equals: tab.id)
                        .onKeyPress(.leftArrow) { move(-1) }
                        .onKeyPress(.rightArrow) { move(1) }
                        .id(tab.id)
                    }
                }
                .padding(.horizontal, Theme.Space.xs)
                .frame(maxHeight: .infinity)
            }
            .scrollIndicators(.never)
            .onScrollGeometryChange(for: [Bool].self) {
                [$0.visibleRect.minX > 1, $0.visibleRect.maxX < $0.contentSize.width - 1]
            } action: {
                hidden = $1
            }
            .overlay(alignment: .leading) { if hidden[0] { fade(from: .trailing, to: .leading) } }
            .overlay(alignment: .trailing) { if hidden[1] { fade(from: .leading, to: .trailing) } }
            .onGeometryChange(for: CGFloat.self) {
                $0.size.width
            } action: {
                width = $0
            }
            .onChange(
                of: [chat?.sideTab?.id.uuidString, chat?.sideTab?.page?.name,
                     "\(Zoom.shared.percent) \(Theme.Space.tabGap)"], initial: true
            ) {
                // Once a new tab has its place, or a page's title. In the middle, where no fade covers it.
                DispatchQueue.main.async {
                    if let id = chat?.sideTab?.id { proxy.scrollTo(id, anchor: .center) }
                }
            }
            .task(id: width) {
                do { try await Task.sleep(for: .milliseconds(120)) } catch { return }
                if let id = chat?.sideTab?.id { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    private func fade(from start: UnitPoint, to end: UnitPoint) -> some View {
        let background = Theme.isTerminal ? Theme.Palette.sidebarBackground : Theme.Palette.windowBackground
        return LinearGradient(
            colors: [background.opacity(0), background],
            startPoint: start, endPoint: end
        )
        .frame(width: 32.zoomed)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The keyboard stays in the row.
    private func move(_ step: Int) -> KeyPress.Result {
        guard let chat, let index = chat.sideTabs.firstIndex(where: { $0.id == focused }),
            chat.sideTabs.indices.contains(index + step)
        else { return .ignored }
        chat.select(chat.sideTabs[index + step])
        focused = chat.sideTabs[index + step].id
        return .handled
    }
}

/// Figma's "Side Tab": quieter than a main tab, without a border.
private struct SideTabBox: View {
    let tab: SideTab
    let selected: Bool
    let accent: Color
    let focused: Bool
    let onSelect: () -> Void
    let onClose: () -> Void
    @State private var hovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control)
        let active = selected || hovered || focused
        HStack(spacing: 6.zoomed) {
            Button(action: onSelect) {
                HStack(spacing: 6.zoomed) {
                    if !Theme.isTerminal {
                        Image(systemName: tab.kind.icon).font(Theme.font(12)).foregroundStyle(
                            Theme.Palette.textSecondary)
                    }
                    ShortName(text: Theme.isTerminal ? tab.name.lowercased() : tab.name, bold: Theme.isTerminal && selected)
                        .foregroundStyle(
                            active ? Theme.Palette.textPrimary
                                : Theme.isTerminal ? Theme.Palette.textMuted : Theme.Palette.textSecondary)
                }
                .padding(.leading, (Theme.isTerminal ? 4 : 10).zoomed)
                .padding(.trailing, active ? 0 : (Theme.isTerminal ? 4 : 10).zoomed)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(tab.spokenName)
            .accessibilityAddTraits(selected ? .isSelected : [])
            if active {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(Theme.font(10))
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .frame(width: 14.zoomed)
                        .padding(.trailing, 8.zoomed)
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Close \(tab.name)")
            }
        }
        .buttonStyle(.plain)
        .frame(height: 28.zoomed)
        .background(
            focused || (selected && !Theme.isTerminal) ? Theme.Palette.selection : hovered ? Theme.Palette.hover : .clear,
            in: shape
        )
        .overlay(alignment: .bottom) {
            if selected && Theme.isTerminal {
                accent.frame(height: 2.zoomed).allowsHitTesting(false)
            }
        }
        .overlay { if focused { shape.strokeBorder(Theme.Palette.focus, lineWidth: 2) } }
        .onHover { hovered = $0 }
        .help(tab.kind == .terminal ? "\(tab.name)\n\(tab.project.abbreviatedPath)" : tab.name)
    }
}

/// As wide as the name, up to 110 points, where its end is cut.
private struct ShortName: View {
    let text: String
    var bold = false

    var body: some View {
        let weight: Font.Weight = bold ? .bold : Theme.isTerminal ? .regular : .medium
        let name = Text(text.directed).font(Theme.Typeface.secondary.weight(weight)).lineLimit(1)
        ViewThatFits(in: .horizontal) {
            name.fixedSize()
            name
        }
        .frame(maxWidth: 110.zoomed)
        .fixedSize(horizontal: true, vertical: false)
    }
}

/// The types under "+" and in the empty panel. Each appears once it is built.
private struct SideTabTypes: View {
    /// Nil where a new chat would open too.
    let chat: Session?
    var highlighted: SideTab.Kind?
    let onOpen: (SideTab.Kind) -> Void

    static func offered(beside chat: Session?) -> [SideTab.Kind] {
        SideTab.Kind.allCases.filter { chat?.offers($0) ?? ($0 != .sideChat) }
    }

    var body: some View {
        let offered = Self.offered(beside: chat)
        VStack(spacing: 2.zoomed) {
            // Only side chats come later; what a provider lacks does not show.
            ForEach(SideTab.Kind.allCases.filter { offered.contains($0) || $0 == .sideChat }, id: \.self) { kind in
                if offered.contains(kind) {
                    SideTabType(kind: kind, highlighted: kind == highlighted) { onOpen(kind) }
                } else {
                    SideTabType(kind: kind, highlighted: false) {}
                        .disabled(true)
                        .opacity(0.5)
                        .help("Available after the first message.")
                        .accessibilityHint("Available after the first message.")
                }
            }
        }
    }
}

private struct SideTabType: View {
    let kind: SideTab.Kind
    let highlighted: Bool
    let onOpen: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10.zoomed) {
                Image(systemName: kind.icon).font(Theme.font(13)).foregroundStyle(
                    Theme.Palette.textSecondary
                )
                .frame(width: 16.zoomed)
                Text(kind.title).font(Theme.Typeface.control).foregroundStyle(
                    Theme.Palette.textPrimary)
                Spacer(minLength: 0)
                if let shortcut = kind.shortcut {
                    Text(shortcut).font(Theme.Typeface.secondary).foregroundStyle(Theme.Palette.textMuted)
                        .accessibilityHidden(true)
                }
            }
            .lineLimit(1)
            .padding(.horizontal, 10.zoomed)
            .frame(height: 34.zoomed)
            .background(
                highlighted ? Theme.Palette.selection : hovered ? Theme.Palette.hover : .clear,
                in: RoundedRectangle(cornerRadius: Theme.Radius.row)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

private struct SideTabMenu: View {
    let panel: SidePanel
    let chat: Session?
    let onOpen: (SideTab.Kind) -> Void
    let onClose: () -> Void
    @State private var highlighted = 0
    @FocusState private var focused: Bool

    var body: some View {
        let kinds = SideTabTypes.offered(beside: chat)
        PopoverSurface(width: 220, border: Theme.Palette.borderStrong) {
            SideTabTypes(chat: chat, highlighted: kinds.indices.contains(highlighted) ? kinds[highlighted] : nil, onOpen: open)
        }
        .fixedSize(horizontal: false, vertical: true)
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .listKeyboardNavigation(
            count: kinds.count, highlighted: $highlighted,
            onSelect: { if kinds.indices.contains($0) { open(kinds[$0]) } }, onClose: onClose
        )
        .onAppear { focused = true }
        // For example a click in the chat.
        .onChange(of: focused) {
            panel.rowFocused = focused
            if !focused { onClose() }
        }
        .onDisappear { panel.rowFocused = false }
    }

    private func open(_ kind: SideTab.Kind) {
        onClose()
        onOpen(kind)
    }
}

// MARK: Content

private struct SideTerminal: View {
    let tab: SideTab
    let panel: SidePanel
    let missing: Bool
    let onCheckFolder: () -> Void

    private static let iTerm = NSWorkspace.shared.urlForApplication(
        withBundleIdentifier: "com.googlecode.iterm2")

    var body: some View {
        Group {
            if let shell = tab.shell {
                VStack(spacing: 0) {
                    header
                    Divider()
                    ShellHost(shell: shell) { panel.takesFocus(tab) }.padding(Theme.Space.xxs)
                }
            } else {
                PanelMessage(
                    icon: "terminal", title: "Folder not found",
                    text:
                        "No terminal can start, because \(tab.project.abbreviatedPath) no longer exists.",
                    action: "Try Again", onAction: onCheckFolder)
            }
        }
        // Also when the folder was put back in Finder.
        .onChange(of: missing, initial: true) { if !missing { tab.openShell() } }
    }

    private var header: some View {
        HStack(spacing: Theme.Space.xs) {
            Text(tab.project.abbreviatedPath)
                .font(Theme.Typeface.path)
                .lineLimit(1)
                .truncationMode(.head)
            Spacer()
            if let iTerm = Self.iTerm {
                let button = Button("Open in iTerm2", systemImage: "arrow.up.forward.app") {
                    NSWorkspace.shared.open(
                        [tab.project.url], withApplicationAt: iTerm,
                        configuration: NSWorkspace.OpenConfiguration())
                }
                // Only the icon where the name would leave no room for the folder.
                Group {
                    if Zoom.shared.percent > 130 { button.labelStyle(.iconOnly) } else { button.fixedSize() }
                }
                .buttonStyle(.borderless)
                .font(Theme.Typeface.caption)
                .help("Open this folder in iTerm2")
            }
        }
        .foregroundStyle(Theme.Palette.textSecondary)
        .padding(.horizontal, 14.zoomed)
        .frame(height: 41.zoomed)
    }
}

/// Figma's "Panel Message": why a side panel tab has nothing to show.
struct PanelMessage: View {
    let icon: String
    let title: String
    let text: String
    var action: String?
    var onAction: () -> Void = {}

    var body: some View {
        VStack(spacing: Theme.Space.xs) {
            Image(systemName: icon).font(Theme.font(17)).foregroundStyle(
                Theme.Palette.textSecondary
            ).accessibilityHidden(true)
            Text(title).font(Theme.Typeface.heading).foregroundStyle(Theme.Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(text).font(Theme.Typeface.control).foregroundStyle(Theme.Palette.textSecondary)
            if let action { PushButton(title: action, action: onAction) }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Theme.Space.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
