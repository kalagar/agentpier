import AppKit
import Observation
import SwiftUI

/// What ⌘K finds and which row is chosen. A new one for each opening, and
/// nothing in it is saved.
@MainActor
@Observable
final class SearchPalette {
    enum Action: String, CaseIterable {
        case newSession = "New session", newTerminal = "New terminal", reopenTab = "Reopen closed tab", addProject = "Add project"
    }

    enum Target {
        case tab(Session), past(PastConversation, Project), project(Project), action(Action)
    }

    struct Entry: Identifiable {
        let id: String
        let name: String
        let target: Target
    }

    struct Section: Identifiable {
        var id: String { title ?? note ?? "" }
        var title: String?
        var entries: [Entry] = []
        /// A line that cannot be chosen.
        var note: String?
    }

    /// "Show all": only the past conversations of this project.
    let scope: Project?
    private let store: SessionStore
    private let past: PastConversations
    /// The past conversations shown before anything is typed.
    private static let latest = 10

    var query = "" {
        didSet { if query != oldValue { chosen = nil; update() } }
    }
    /// The groups in their order, without the empty ones.
    private(set) var sections: [Section] = []
    private(set) var chosen: String?
    @ObservationIgnored private var updates = 0

    init(store: SessionStore, past: PastConversations, scope: Project? = nil) {
        self.store = store
        self.past = past
        self.scope = scope
        update()
    }

    /// Finds everything again, now and whenever a tab, a project or a
    /// conversation changes. The chosen row stays if it can.
    private func update() {
        updates += 1
        let current = updates
        sections = withObservationTracking { find() } onChange: { [weak self] in
            Task { @MainActor in if let self, self.updates == current { self.update() } }
        }
        if chosenEntry == nil { chosen = first }
    }

    private var text: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var searched: [Project] { scope.map { [$0] } ?? store.projects }

    /// Where a name contains the typed text. Signs are taken as they are.
    func match(in name: String) -> Range<String.Index>? {
        name.range(of: text, options: [.caseInsensitive, .diacriticInsensitive])
    }

    var failures: [String] { past.failures(in: searched) }

    private func find() -> [Section] {
        let text = text
        func found(_ entries: [Entry]) -> [Entry] { text.isEmpty ? entries : entries.filter { match(in: $0.name) != nil } }

        // "Show all" has no group of open tabs, and continues a list that has them.
        let open = scope == nil ? store.openConversations : []
        var conversations = searched.flatMap { project in
            past.conversations(in: project, except: open).map { (conversation: $0, project: project) }
        }
        if !text.isEmpty { conversations.removeAll { match(in: $0.conversation.title) == nil } }
        // Pinned ones first, also before the list is cut.
        conversations.sort {
            let pins = (store.isPinned($0.conversation), store.isPinned($1.conversation))
            return pins.0 == pins.1 ? PastConversation.isNewer($0.conversation, $1.conversation) : pins.0
        }
        if text.isEmpty, scope == nil { conversations = Array(conversations.prefix(Self.latest)) }
        let reading = past.isReading(searched)
        var sections = [Section(title: "Past conversations", entries: conversations.map {
            Entry(id: "past \($0.project.path) \($0.conversation.key)", name: $0.conversation.title, target: .past($0.conversation, $0.project))
        }, note: reading ? "Reading conversations…" : nil)]

        var actions: [Entry] = []
        if scope == nil {
            sections.insert(Section(title: "Open tabs", entries: found(store.projects.flatMap(store.tabs).map {
                Entry(id: "tab \($0.id)", name: $0.title, target: .tab($0))
            })), at: 0)
            sections.append(Section(title: "Projects", entries: found(store.projects.map {
                Entry(id: "project \($0.path)", name: $0.name, target: .project($0))
            })))
            // These always show, as long as they can do something.
            actions = Action.allCases.filter {
                switch $0 {
                case .newSession, .newTerminal: store.selectedProject != nil
                case .reopenTab: store.canReopen
                case .addProject: true
                }
            }.map { Entry(id: "action \($0.rawValue)", name: $0.rawValue, target: .action($0)) }
        }
        if !reading, sections.allSatisfy(\.entries.isEmpty), text.isEmpty ? scope != nil : found(actions).isEmpty {
            sections.append(Section(note: "No results"))
        }
        sections.append(Section(title: "Actions", entries: actions))
        return sections.filter { !$0.entries.isEmpty || $0.note != nil }
    }

    // MARK: The chosen row

    /// The first match. An action that only shows because it always does is not one.
    private var first: String? {
        sections.lazy.flatMap(\.entries).first {
            if case .action = $0.target { return self.match(in: $0.name) != nil || self.text.isEmpty }
            return true
        }?.id
    }

    /// Headings and notes are skipped, and the end leads to the start.
    func move(_ step: Int) {
        let ids = sections.flatMap(\.entries).map(\.id)
        guard !ids.isEmpty else { return }
        let index = ids.firstIndex { $0 == chosen }
        chosen = ids[index.map { ($0 + step + ids.count) % ids.count } ?? (step > 0 ? 0 : ids.count - 1)]
    }

    var chosenEntry: Entry? { sections.lazy.flatMap(\.entries).first { $0.id == self.chosen } }
}

// MARK: Window

/// Holds something above the dimmed workspace. As a window of its own it takes the
/// keyboard, so drafts, their selection and shells below stay as they are.
@MainActor
class OverlayPanel: NSPanel {
    let onClose: () -> Void
    private let scrim = NSView()

    init(_ name: String, over window: NSWindow, onClose: @escaping () -> Void, view: some View) {
        self.onClose = onClose
        super.init(contentRect: window.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        title = name
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        isRestorable = false
        hidesOnDeactivate = false
        animationBehavior = .none
        collectionBehavior = [.fullScreenAuxiliary]
        // Said explicitly, a window also gets the clicks on its clear parts.
        ignoresMouseEvents = false
        let content = NSHostingView(rootView: view)
        content.sizingOptions = [] // A long list must not make the window larger.
        contentView = content
        setFrame(window.frame, display: false)

        // In the workspace itself, so it has the shape of that window.
        if let frame = window.contentView?.superview {
            scrim.wantsLayer = true
            NSApp.effectiveAppearance.performAsCurrentDrawingAppearance {
                scrim.layer?.backgroundColor = NSColor(Theme.Palette.scrim).cgColor
            }
            scrim.frame = frame.bounds
            scrim.autoresizingMask = [.width, .height]
            frame.addSubview(scrim)
        }
        window.addChildWindow(self, ordered: .above)
        makeKeyAndOrderFront(nil)
    }

    func dismiss() {
        scrim.removeFromSuperview()
        parent?.removeChildWindow(self)
        orderOut(nil)
    }

    override var canBecomeKey: Bool { true }
    /// ⌘W
    override func performClose(_ sender: Any?) { onClose() }
}

@MainActor
final class PalettePanel: OverlayPanel {
    let palette: SearchPalette
    private let onOpen: (SearchPalette.Entry, _ newTab: Bool) -> Void

    init(palette: SearchPalette, over window: NSWindow, onOpen: @escaping (SearchPalette.Entry, _ newTab: Bool) -> Void, onClose: @escaping () -> Void) {
        self.palette = palette
        self.onOpen = onOpen
        super.init("Search", over: window, onClose: onClose,
                   view: PaletteView(palette: palette, onOpen: { onOpen($0, false) }, onClose: onClose))
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type != .keyDown || !take(event) { super.sendEvent(event) }
    }

    /// Keys with ⌘ come here first.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        take(event) || super.performKeyEquivalent(with: event)
    }

    private func take(_ event: NSEvent) -> Bool {
        // An accent in progress is confirmed or cancelled with the same keys.
        if let editor = firstResponder as? NSTextView, editor.hasMarkedText() { return false }
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        switch (event.keyCode, flags) {
        case (125, []): palette.move(1)
        case (126, []): palette.move(-1)
        case (53, []): onClose()
        case (36, []), (76, []), (36, .command), (76, .command):
            if !event.isARepeat, let entry = palette.chosenEntry { onOpen(entry, flags == .command) }
        default: return false
        }
        return true
    }
}

// MARK: Views

/// Terminal's name on the palette's top edge.
private struct PaletteTitle: ViewModifier {
    func body(content: Content) -> some View {
        content.overlay(alignment: .topLeading) {
            if Theme.isTerminal {
                Text("─ command palette · ⌘K ─")
                    .font(Theme.Typeface.secondary.weight(.bold))
                    .foregroundStyle(Theme.Palette.accountOrange)
                    .padding(.horizontal, 4.zoomed)
                    .background(Theme.Palette.popoverBackground)
                    .padding(.leading, 8.zoomed)
                    .offset(y: -9.zoomed)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// Figma's "05 Search Palette".
private struct PaletteView: View {
    @Bindable var palette: SearchPalette
    let onOpen: (SearchPalette.Entry) -> Void
    let onClose: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear.contentShape(Rectangle()).onTapGesture(perform: onClose).accessibilityHidden(true)
            VStack(spacing: 0) {
                field
                line
                PaletteResults(palette: palette, onOpen: onOpen)
                ForEach(palette.failures, id: \.self) { reason in
                    NoticeBox(text: reason) { EmptyView() }
                        .fixedSize(horizontal: false, vertical: true)
                        .padding([.horizontal, .bottom], Theme.Space.xs)
                }
                line
                hints
            }
            .background(Theme.Palette.popoverBackground)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.popover))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.popover).strokeBorder(Theme.isTerminal ? Theme.Palette.accountOrange : Theme.Palette.borderStrong))
            .shadow(color: .black.opacity(0.25), radius: 25, y: 25)
            .modifier(PaletteTitle())
            .frame(maxWidth: (Theme.isTerminal ? 720 : 640).zoomed)
            .padding(.top, (Theme.isTerminal ? 84 : 72).zoomed)
            .padding([.horizontal, .bottom], Theme.Space.md)
        }
        .zoomedDefaults()
        .ignoresSafeArea()
        .onAppear { focused = true }
        .onChange(of: palette.query) { announce("\(palette.sections.map(\.entries.count).reduce(0, +)) results. \(spoken)") }
        .onChange(of: palette.chosen) { announce(spoken) }
    }

    private var line: some View { Rectangle().fill(Theme.Palette.border).frame(height: 1) }

    private var field: some View {
        HStack(spacing: Theme.Space.sm) {
            Group {
                if Theme.isTerminal {
                    Text("❯").foregroundStyle(Theme.Palette.success)
                } else {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.Palette.textSecondary)
                }
            }
            .font(Theme.font(15))
            .frame(width: 18.zoomed).accessibilityHidden(true)
            if let scope = palette.scope {
                Text(scope.name)
                    .font(Theme.Typeface.secondary)
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .lineLimit(1)
                    .layoutPriority(1)
                    .padding(.horizontal, 6.zoomed)
                    .padding(.vertical, 2.zoomed)
                    .background(Theme.Palette.selection, in: RoundedRectangle(cornerRadius: Theme.Radius.key))
            }
            TextField("Search", text: $palette.query, prompt: Text("Search").foregroundStyle(Theme.Palette.textPlaceholder))
                .textFieldStyle(.plain)
                .font(Theme.font(15))
                .foregroundStyle(Theme.Palette.textPrimary)
                .tint(Theme.Palette.focus)
                .focused($focused)
                .frame(minWidth: 120.zoomed)
                .accessibilityLabel(palette.scope.map { "Search the past conversations of \($0.name)" } ?? "Search")
            Text(Theme.isTerminal ? "\(palette.sections.map(\.entries.count).reduce(0, +))" : "⌘K")
                .font(Theme.Typeface.key).foregroundStyle(Theme.Palette.textMuted).fixedSize().accessibilityHidden(true)
        }
        .padding(.horizontal, Theme.Space.md)
        .frame(height: 47.zoomed)
    }

    private var hints: some View {
        HStack(spacing: Theme.Space.md) {
            ForEach([("↑↓", "Move"), ("⏎", "Open"), ("⌘⏎", "Open in new tab"), ("esc", "Close")], id: \.0) { keys, label in
                Text("\(Text(keys).font(Theme.Typeface.key).foregroundStyle(Theme.Palette.textSecondary)) \(Theme.isTerminal ? label.lowercased() : label)")
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Space.md)
        .frame(height: 35.zoomed)
        .background(Theme.Palette.elevated)
    }

    // MARK: VoiceOver

    /// The cursor stays in the field, so the chosen row is spoken.
    private func announce(_ text: @autoclosure () -> String) {
        guard NSWorkspace.shared.isVoiceOverEnabled else { return }
        AccessibilityNotification.Announcement(text()).post()
    }

    private var spoken: String {
        for section in palette.sections {
            guard let entry = section.entries.first(where: { $0.id == palette.chosen }) else { continue }
            let row = PaletteRow(palette: palette, entry: entry)
            return [section.title, row.spoken].compactMap { $0 }.joined(separator: ", ")
        }
        return ""
    }
}

private struct PaletteResults: View {
    let palette: SearchPalette
    let onOpen: (SearchPalette.Entry) -> Void

    private static let top = "top"
    // With half of the 2 points between two rows above and below each.
    private var rowHeight: CGFloat { 36.zoomed }
    private var sections: [SearchPalette.Section] { palette.sections }
    private func headingHeight(_ section: SearchPalette.Section) -> CGFloat {
        section.title == nil ? 0 : (section.id == sections.first?.id ? 25.5 : 30.5).zoomed
    }
    /// The list draws only the rows in view, so it cannot tell its height.
    private var height: CGFloat {
        sections.reduce(15.zoomed) { height, section in
            height + headingHeight(section) + CGFloat(section.entries.count + (section.note == nil ? 0 : 1)) * rowHeight
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: 8.zoomed).id(Self.top)
                    ForEach(sections) { section in
                        if let title = section.title {
                            Text(Theme.isTerminal ? title.lowercased() : title)
                                .accessibilityLabel(title)
                                .font(Theme.isTerminal ? Theme.Typeface.secondary : Theme.Typeface.sectionLabel)
                                .foregroundStyle(Theme.Palette.textMuted)
                                .padding(.horizontal, Theme.Space.md)
                                .padding(.bottom, 3.zoomed)
                                .frame(height: headingHeight(section), alignment: .bottom)
                                .accessibilityAddTraits(.isHeader)
                        }
                        ForEach(section.entries) { entry in
                            Button { onOpen(entry) } label: {
                                PaletteRow(palette: palette, entry: entry)
                            }
                            .buttonStyle(.plain)
                            .focusable(false)
                            .padding(.horizontal, Theme.Space.xs)
                            .frame(height: rowHeight)
                        }
                        if let note = section.note {
                            Text(note)
                                .font(Theme.Typeface.control)
                                .foregroundStyle(Theme.Palette.textMuted)
                                .padding(.horizontal, 18.zoomed)
                                .frame(height: rowHeight)
                        }
                    }
                }
                .padding(.bottom, 7.zoomed)
            }
            .frame(maxHeight: height)
            .onChange(of: palette.query) { proxy.scrollTo(Self.top, anchor: .top) }
            .onChange(of: palette.chosen) {
                // With the first row, its heading.
                if palette.chosen == sections.first?.entries.first?.id { proxy.scrollTo(Self.top, anchor: .top) }
                else if let id = palette.chosen { proxy.scrollTo(id) }
            }
        }
    }
}

/// Figma's "List Row".
private struct PaletteRow: View {
    let palette: SearchPalette
    let entry: SearchPalette.Entry
    @State private var hovering = false
    private var chosen: Bool { entry.id == palette.chosen }

    var body: some View {
        HStack(spacing: 10.zoomed) {
            icon.frame(width: 16.zoomed, height: 16.zoomed)
            HStack(spacing: Theme.Space.xs) {
                name.font(Theme.Typeface.control).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1).layoutPriority(1)
                if let detail {
                    Text(detail).font(Theme.Typeface.secondary).foregroundStyle(Theme.Palette.textMuted)
                        .lineLimit(1).truncationMode(.middle).layoutPriority(isPath ? 0 : 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Group {
                if case .tab(let session) = entry.target, let state = palette.state(of: session) {
                    StateLabel(state: state).font(Theme.Typeface.caption)
                }
                if let trailing { Text(trailing).font(Theme.Typeface.secondary).foregroundStyle(Theme.Palette.textMuted) }
            }
            .fixedSize()
        }
        .padding(.horizontal, 10.zoomed)
        .frame(height: 34.zoomed)
        .background(chosen ? Theme.Palette.selection : hovering ? Theme.Palette.hover : .clear,
                    in: RoundedRectangle(cornerRadius: Theme.Radius.row))
        .overlay(alignment: .leading) {
            if chosen && Theme.isTerminal { Theme.Palette.accountOrange.frame(width: 3.zoomed) }
        }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .help(entry.name)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    @ViewBuilder
    private var icon: some View {
        switch entry.target {
        case .tab(let session):
            BrandGlyph(mark: session.agent.mark, color: session.agent.accent)
        case .past(let conversation, _):
            BrandGlyph(mark: conversation.agent.mark, color: conversation.agent.accent)
        case .project: symbol("folder")
        case .action(.newSession): symbol("plus")
        case .action(.newTerminal): symbol("terminal")
        case .action(.reopenTab): symbol("clock.arrow.circlepath")
        case .action(.addProject): symbol("folder.badge.plus")
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).font(Theme.font(13)).foregroundStyle(Theme.Palette.textSecondary)
    }

    /// The match in bold.
    private var name: Text {
        // A title can be a whole first message, of which one line shows.
        let shown = String(entry.name.prefix(300))
        guard let match = palette.match(in: shown) else { return Text(shown.directed) }
        var found = Text(shown[match]).fontWeight(.semibold)
        if Theme.isTerminal { found = found.foregroundStyle(Theme.Palette.accountOrange) }
        let mark = String(shown.directed.dropLast(shown.count))
        return Text("\(mark)\(Text(shown[..<match.lowerBound]))\(found)\(Text(shown[match.upperBound...]))")
    }

    /// A long title gives way to the name of its project, but not to a path.
    private var isPath: Bool { if case .project = entry.target { true } else { false } }

    private var detail: String? {
        switch entry.target {
        case .tab(let session): session.project.name
        case .past(_, let project): project.name
        case .project(let project): project.abbreviatedPath
        case .action: nil
        }
    }

    private var trailing: String? {
        switch entry.target {
        case .tab: chosen ? "⏎ Go to tab" : nil
        case .past(let conversation, _): RelativeTime.longAge(conversation.last)
        case .project: nil
        case .action(.newSession): "⌘N"
        case .action(.newTerminal): "⌘T"
        case .action(.reopenTab): "⇧⌘T"
        case .action(.addProject): "⌘O"
        }
    }

    var spoken: String {
        var parts = [entry.name, detail]
        switch entry.target {
        case .tab(let session):
            parts.insert(session.agent.label, at: 0)
            parts.append(palette.state(of: session)?.rawValue)
        case .past(let conversation, _):
            parts.insert(conversation.agent.label, at: 0)
            parts.append(trailing)
        case .project, .action: break
        }
        return parts.compactMap { $0 }.joined(separator: ", ")
    }
}

private extension SearchPalette {
    /// As in the row of tabs, a new tab has no state yet.
    func state(of session: Session) -> TabState? { session.isNew ? nil : store.state(of: session) }
}
