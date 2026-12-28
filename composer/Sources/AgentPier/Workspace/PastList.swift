import SwiftUI

/// The latest past conversations of a project: "Earlier" in the sidebar, and
/// "Continue in" on a new tab. Shows nothing without any.
struct PastList: View {
    let past: PastConversations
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
        let all = past.conversations(in: project, except: []), latest = all.prefix(3)
        let more = compact && all.count > latest.count
        let rows = latest.map(\.key) + (more ? [Self.showAll] : [])
        // Figma does not draw it here; once, where the list always shows.
        let failures = compact ? past.failures(in: project) : []
        if !latest.isEmpty || !failures.isEmpty {
            VStack(alignment: .leading, spacing: 2.zoomed) {
                if !latest.isEmpty {
                    Text(compact ? "Earlier" : "Continue in \(project.name)")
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
                            ForEach(latest, id: \.key) { conversation in
                                Button {
                                    onOpen(conversation)
                                } label: {
                                    PastRow(conversation: conversation, age: RelativeTime.age(conversation.last, now: max(time.date, .now)),
                                            compact: compact)
                                }
                                .buttonStyle(.plain)
                                // Return does not press a button, and Tab skips the rows of a list.
                                .focusable(interactions: compact ? .automatic : .activate)
                                .focused(focus, equals: conversation.key)
                                .onKeyPress(keys: [.return, .space]) { _ in onOpen(conversation); return .handled }
                                .onKeyPress(keys: [.upArrow, .downArrow]) { move(from: conversation.key, $0, in: rows) }
                                .help("\(conversation.title)\n\(conversation.agent.label)")
                                .accessibilityLabel("\(conversation.agent.label), \(conversation.title)")
                                .accessibilityValue(RelativeTime.age(conversation.last))
                            }
                        }
                    }
                }
                if more {
                    Button(action: onShowAll) { ShowAllLabel() }
                        .buttonStyle(.plain)
                        .focusable()
                        .focused(focus, equals: Self.showAll)
                        .onKeyPress(keys: [.return, .space]) { _ in onShowAll(); return .handled }
                        .onKeyPress(keys: [.upArrow, .downArrow]) { move(from: Self.showAll, $0, in: rows) }
                        .help("Search all past conversations of \(project.name)")
                }
                ForEach(failures, id: \.self) { reason in
                    NoticeBox(text: reason) { EmptyView() }
                        .lineLimit(nil) // A sidebar list sets one line.
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, Theme.Space.xxs)
                }
            }
            .padding(.leading, compact ? 20.zoomed : 0)
            .overlay(alignment: .leading) {
                if compact && Theme.isTerminal {
                    Theme.Palette.borderStrong.frame(width: 1).padding(.leading, 7.zoomed)
                        .accessibilityHidden(true).allowsHitTesting(false)
                }
            }
            // With the space of the note above it, Figma's 32 points.
            .padding(.top, compact ? 0 : 22.zoomed)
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
        Text("Show all")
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
    @State private var hovering = false

    var body: some View {
        HStack(spacing: (compact ? 6 : 10).zoomed) {
            BrandGlyph(mark: conversation.agent.mark, color: conversation.agent.accent, size: compact ? 12 : 16)
            Text(conversation.title)
                .font(compact ? Theme.Typeface.secondary : Theme.Typeface.control)
                .foregroundStyle(hovering || !compact ? Theme.Palette.textPrimary : Theme.Palette.textSecondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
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
