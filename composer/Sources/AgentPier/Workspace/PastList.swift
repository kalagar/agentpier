import SwiftUI

/// The latest past conversations of a project: "Earlier" in the sidebar, and
/// "Continue in" on a new tab. Shows nothing without any.
struct PastList: View {
    let store: SessionStore
    let past: PastConversations
    let project: Project
    /// For the sidebar.
    let compact: Bool
    /// The key of the conversation that has the keyboard.
    let focus: FocusState<String?>.Binding
    let onOpen: (PastConversation) -> Void

    var body: some View {
        let latest = past.conversations(in: project, except: store.openConversations).prefix(3)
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
                                    // An opened row leaves the list, and a double click would open the next one too.
                                    if let event = NSApp.currentEvent, event.type == .leftMouseUp, event.clickCount > 1 { return }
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
                                .onKeyPress(keys: [.upArrow, .downArrow]) { press in
                                    guard let index = latest.firstIndex(where: { $0.key == conversation.key }) else { return .ignored }
                                    let next = index + (press.key == .upArrow ? -1 : 1)
                                    if latest.indices.contains(next) { focus.wrappedValue = latest[next].key }
                                    return .handled
                                }
                                .help("\(conversation.title)\n\(conversation.agent.label)")
                                .accessibilityLabel("\(conversation.agent.label), \(conversation.title)")
                                .accessibilityValue(RelativeTime.age(conversation.last))
                            }
                        }
                    }
                }
                ForEach(failures, id: \.self) { reason in
                    NoticeBox(text: reason) { EmptyView() }
                        .lineLimit(nil) // A sidebar list sets one line.
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, Theme.Space.xxs)
                }
            }
            .padding(.leading, compact ? 20.zoomed : 0)
            // With the space of the note above it, Figma's 32 points.
            .padding(.top, compact ? 0 : 22.zoomed)
        }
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
                    in: RoundedRectangle(cornerRadius: compact ? 6.zoomed : Theme.Radius.row))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
}
