import SwiftUI

/// The pinned chats of a project, then its latest past ones: "Earlier" in the sidebar, and
/// "Continue in" on a new tab. Shows nothing without any.
struct PastList: View {
    let past: PastConversations
    let store: SessionStore
    let project: Project
    /// For the sidebar.
    let compact: Bool
    /// The key of the conversation that has the keyboard.
    let focus: FocusState<String?>.Binding
    let onOpen: (PastConversation) -> Void
    let onShowAll: () -> Void
    /// Has the keyboard like a conversation, whose keys contain a space.
    private static let showAll = "show-all"

    var body: some View {
        // Open ones stay: if a clicked row left, the next one would move under the pointer.
        let listed = past.conversations(in: project, except: [])
        let known = Set(listed.map(\.key))
        var links = store.links
        // A new fork is not on disk yet.
        let unlisted: [PastConversation] = store.tabs(of: project).compactMap { tab in
            guard let from = tab.forkedFrom else { return nil }
            let row = PastConversation(id: tab.chat.sessionID ?? tab.id.uuidString, agent: tab.agent, title: tab.title, last: Date())
            links[row.key] = from
            return known.contains(row.key) ? nil : row
        }
        let all = unlisted + listed
        let marked = store.pinned(in: project, listed: all)
        let others = all.filter { !store.isPinned($0) }, latest = Array(others.prefix(3))
        let tree = Self.nest(marked + latest, from: all, links: links)
        let roots = Set(marked.map(\.key))
        let pinned = tree.filter { roots.contains($0.root) }, earlier = tree.filter { !roots.contains($0.root) }
        let more = compact && others.count > latest.count
        let rows = (pinned + earlier).map(\.conversation.key) + (more ? [Self.showAll] : [])
        // Figma does not draw it here; once, where the list always shows.
        let failures = compact ? past.failures(in: project) : []
        if !pinned.isEmpty || !earlier.isEmpty || !failures.isEmpty {
            VStack(alignment: .leading, spacing: 2.zoomed) {
                if !pinned.isEmpty { group("Pinned", pinned, keys: rows, last: earlier.isEmpty && !more) }
                if !earlier.isEmpty {
                    group(compact ? "Earlier" : "Continue in \(project.name)", earlier, keys: rows, last: !more)
                }
                if more {
                    Button(action: onShowAll) { ShowAllLabel() }
                        .buttonStyle(.plain)
                        .focusable()
                        .focused(focus, equals: Self.showAll)
                        .onKeyPress(keys: [.return, .space]) { _ in onShowAll(); return .handled }
                        .onKeyPress(keys: [.upArrow, .downArrow]) { move(from: Self.showAll, $0, in: rows) }
                        .help("Search all past conversations of \(project.name)")
                        .accessibilityLabel("Show all")
                }
                ForEach(failures, id: \.self) { reason in
                    NoticeBox(text: reason) { EmptyView() }
                        .lineLimit(nil) // A sidebar list sets one line.
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, Theme.Space.xxs)
                }
            }
            .padding(.leading, compact ? (Theme.isTerminal ? 4 : 20).zoomed : 0)
            // With the space of the note above it, Figma's 32 points.
            .padding(.top, compact ? 0 : 22.zoomed)
            .motion(value: rows)
        }
    }

    struct Nested {
        let conversation: PastConversation
        /// How many originals are above it.
        let depth: Int
        /// The key of the topmost one.
        let root: String
    }

    /// `shown` with each fork under its original, which comes along if it was not shown.
    static func nest(_ shown: [PastConversation], from all: [PastConversation], links: [String: String]) -> [Nested] {
        let known = Dictionary(all.map { ($0.key, $0) }) { first, _ in first }
        var roots: [String] = [], children: [String: [String]] = [:], seen: Set<String> = []
        for row in shown {
            var key = row.key
            while seen.insert(key).inserted {
                guard let parent = links[key], known[parent] != nil else { roots.append(key); break }
                children[parent, default: []].append(key)
                key = parent
            }
        }
        func walk(_ key: String, _ depth: Int, _ root: String) -> [Nested] {
            guard let conversation = known[key] ?? shown.first(where: { $0.key == key }) else { return [] }
            return [Nested(conversation: conversation, depth: depth, root: root)]
                + (children[key] ?? []).flatMap { walk($0, depth + 1, root) }
        }
        return roots.flatMap { walk($0, 0, $0) }
    }

    /// `last`: nothing follows, so Terminal's line ends here.
    @ViewBuilder
    private func group(_ title: String, _ nested: [Nested], keys: [String], last: Bool) -> some View {
        Text(title)
            .font(compact ? Theme.Typeface.sectionLabel : Theme.Typeface.secondary.weight(.medium))
            .foregroundStyle(Theme.Palette.textMuted)
            .lineLimit(1)
            .padding(.horizontal, Theme.Space.xs)
            .padding(.vertical, compact ? Theme.Space.xxs : 0)
            .padding(.bottom, compact ? 0 : 6.zoomed)
            .accessibilityAddTraits(.isHeader)
        // Ages change while nothing else does.
        TimelineView(.periodic(from: .now, by: 60)) { time in
            VStack(spacing: 2.zoomed) {
                ForEach(nested, id: \.conversation.key) { row in
                    let conversation = row.conversation
                    Button {
                        onOpen(conversation)
                    } label: {
                        PastRow(conversation: conversation, age: RelativeTime.age(conversation.last, now: max(time.date, .now)),
                                compact: compact,
                                branch: compact && Theme.isTerminal
                                    ? (!last || conversation.key != nested.last?.conversation.key ? "├" : "└") : nil)
                            .padding(.leading, (CGFloat(min(row.depth, 3)) * 16).zoomed)
                    }
                    .buttonStyle(.plain)
                    .transition(.move(edge: .leading).combined(with: .opacity))
                    // Return does not press a button, and Tab skips the rows of a list.
                    .focusable(interactions: compact ? .automatic : .activate)
                    .focused(focus, equals: conversation.key)
                    .onKeyPress(keys: [.return, .space]) { _ in onOpen(conversation); return .handled }
                    .onKeyPress(keys: [.upArrow, .downArrow]) { move(from: conversation.key, $0, in: keys) }
                    .contextMenu {
                        let pinned = store.isPinned(conversation)
                        Button(pinned ? "Unpin Chat" : "Pin Chat") { store.pin(conversation, in: project, !pinned) }
                    }
                    .help("\(conversation.title)\n\(conversation.agent.label)")
                    .accessibilityLabel("\(conversation.agent.label), \(conversation.title)")
                    .accessibilityValue(RelativeTime.age(conversation.last))
                }
            }
        }
    }

    private func move(from row: String, _ press: KeyPress, in rows: [String]) -> KeyPress.Result {
        guard let index = rows.firstIndex(of: row) else { return .ignored }
        let next = index + (press.key == .upArrow ? -1 : 1)
        if rows.indices.contains(next) { focus.wrappedValue = rows[next] }
        return .handled
    }
}

private struct ShowAllLabel: View {
    @State private var hovering = false

    var body: some View {
        Text(Theme.isTerminal ? "└ Show all" : "Show all")
            .font(Theme.Typeface.caption)
            .foregroundStyle(hovering ? Theme.Palette.textPrimary : Theme.Palette.textMuted)
            .padding(.horizontal, 8.zoomed)
            .frame(maxWidth: .infinity, minHeight: 26.zoomed, alignment: .leading)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
    }
}

/// Figma's "List Row".
private struct PastRow: View {
    let conversation: PastConversation
    let age: String
    let compact: Bool
    /// Terminal's line from the project to this row.
    let branch: String?
    @State private var hovering = false

    var body: some View {
        HStack(spacing: (compact ? 6 : 10).zoomed) {
            if let branch {
                Text(branch).font(Theme.Typeface.secondary).foregroundStyle(Theme.Palette.textMuted)
                    .accessibilityHidden(true)
            }
            BrandGlyph(mark: conversation.agent.mark, color: conversation.agent.accent, size: compact ? 12 : 16)
            Text(conversation.title.directed)
                .font(compact ? Theme.Typeface.secondary : Theme.Typeface.control)
                .foregroundStyle(hovering || !compact ? Theme.Palette.textPrimary : Theme.Palette.textSecondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: conversation.title.directedAlignment)
            Text(age)
                .font(compact ? Theme.Typeface.caption : Theme.Typeface.secondary)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize()
        }
        .padding(.horizontal, (compact ? 8 : 10).zoomed)
        .frame(height: (compact ? 26 : 34).zoomed)
        .background(hovering ? Theme.Palette.selection : .clear,
                    in: RoundedRectangle(cornerRadius: compact ? Theme.Radius.corner(6) : Theme.Radius.row))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
}
