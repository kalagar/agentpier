import SwiftUI

private typealias Palette = Theme.Palette
private typealias Typeface = Theme.Typeface

/// A changes tab: the files that the chat's agent and its subagents edited.
/// View only.
struct ChangesView: View {
    let tab: SideTab
    let chat: Session
    let panel: SidePanel
    @FocusState private var focused: Bool

    var body: some View {
        let files = ChangedFile.list(chat.chat.edits, in: chat.project.path)
        Group {
            switch chat.chat.pastEdits {
            case .unread, .reading:
                ProgressView().controlSize(.small).zoomedControl()
                    .accessibilityLabel("Reading the edits")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed where files.isEmpty:
                PanelMessage(
                    icon: SideTab.Kind.changes.icon, title: "Cannot read the edits",
                    text: "The earlier messages of this chat could not be read.",
                    action: "Try Again", onAction: read)
            case .none, .read, .failed:
                if files.isEmpty {
                    PanelMessage(
                        icon: SideTab.Kind.changes.icon, title: "No edits yet",
                        text: "Files that \(chat.agent.provider.name) edits in this chat appear here.")
                } else {
                    list(files)
                }
            }
        }
        // So that ⌘W means this tab after a click in it.
        .contentShape(Rectangle())
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .simultaneousGesture(TapGesture().onEnded { focused = true })
        .onChange(of: focused) { panel.focusedContent = focused ? tab.id : nil }
        // A step later: it cannot take it while the panel is still opening.
        .onChange(of: panel.focusRequests, initial: true) {
            if panel.takesFocus(tab) { DispatchQueue.main.async { focused = true } }
        }
        .onDisappear { if panel.focusedContent == tab.id { panel.focusedContent = nil } }
        .task { await chat.readPastEdits() }
    }

    private func read() { Task { await chat.readPastEdits() } }

    private func list(_ files: [ChangedFile]) -> some View {
        let selected = files.first { $0.id == tab.selectedFile }
            ?? files.first { tab.selectedFile.map($0.replaced.contains) ?? false } ?? files[0]
        return GeometryReader { place in
            VStack(spacing: 0) {
                summary(files)
                Hairline(.horizontal)
                if case .failed = chat.chat.pastEdits { incomplete }
                ScrollView {
                    LazyVStack(spacing: 2.zoomed) {
                        ForEach(files) { file in
                            FileRow(file: file, selected: file.id == selected.id) { tab.selectedFile = file.id }
                        }
                    }
                    .padding(Theme.Space.xs)
                }
                // Many files leave room for the diff.
                .frame(height: min(CGFloat(files.count) * (FileRow.height + 2.zoomed) - 2.zoomed + 2 * Theme.Space.xs, place.size.height * 0.4))
                Hairline(.horizontal)
                FileDiffs(file: selected).id(selected.id)
            }
        }
        // Otherwise a new file in front, such as one from an earlier message, would take its place.
        .onChange(of: selected.id, initial: true) { tab.selectedFile = selected.id }
    }

    private func summary(_ files: [ChangedFile]) -> some View {
        HStack(spacing: Theme.Space.sm) {
            Text("\(files.count) file\(files.count == 1 ? "" : "s") changed")
                .font(Typeface.secondary)
                .foregroundStyle(Palette.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            if files.contains(where: { !$0.diffs.isEmpty }) {
                let added = files.reduce(0) { $0 + $1.added }, removed = files.reduce(0) { $0 + $1.removed }
                LineCounts(added: added, removed: removed, spacing: Theme.Space.sm).font(Typeface.path)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 14.zoomed)
        .frame(height: 38.zoomed)
        .accessibilityElement(children: .combine)
    }

    /// Only the edits since the chat was reopened are known.
    private var incomplete: some View {
        VStack(spacing: 0) {
            HStack(spacing: Theme.Space.xs) {
                Text("The earlier edits could not be read.")
                    .foregroundStyle(Palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("Try Again", action: read).buttonStyle(.borderless)
            }
            .font(Typeface.secondary)
            .padding(.horizontal, 14.zoomed)
            .padding(.vertical, Theme.Space.xs)
            Hairline(.horizontal)
        }
    }
}

private struct LineCounts: View {
    let added: Int
    let removed: Int
    let spacing: CGFloat

    var body: some View {
        HStack(spacing: spacing) {
            Text(verbatim: "+\(added)").foregroundStyle(Palette.success).accessibilityLabel("\(added) lines added")
            Text(verbatim: "−\(removed)").foregroundStyle(Palette.error).accessibilityLabel("\(removed) lines removed")
        }
        .fixedSize()
    }
}

/// Figma's "File Row".
private struct FileRow: View {
    static var height: CGFloat { 30.zoomed }
    let file: ChangedFile
    let selected: Bool
    let onSelect: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: Theme.Space.xs) {
                Text(file.kind.rawValue)
                    .font(Typeface.key.weight(.bold))
                    .foregroundStyle(file.kind.colour)
                    .frame(width: 14.zoomed, alignment: .leading)
                    .accessibilityLabel(file.kind.name)
                Text(file.path)
                    .font(Typeface.path)
                    .foregroundStyle(selected ? Palette.textPrimary : Palette.textSecondary)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !file.diffs.isEmpty {
                    LineCounts(added: file.added, removed: file.removed, spacing: Theme.Space.xs).font(Typeface.key)
                }
            }
            .lineLimit(1)
            .padding(.horizontal, 10.zoomed)
            .frame(height: Self.height)
            .background(selected ? Palette.selection : hovered ? Palette.hover : .clear, in: RoundedRectangle(cornerRadius: Theme.Radius.row))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(file.path)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

private extension ChangedFile.Kind {
    var name: String {
        switch self {
        case .modified: "Modified"
        case .added: "Added"
        case .deleted: "Deleted"
        }
    }
    var colour: Color {
        switch self {
        case .modified: Palette.warning
        case .added: Palette.success
        case .deleted: Palette.error
        }
    }
}

/// The path of the selected file and a box for each of its edits.
private struct FileDiffs: View {
    let file: ChangedFile

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control)
        ScrollView {
            // Not lazy: only the lines in the boxes are, so the scroll position holds.
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(file.oldPath.map { "\($0) → \(file.path)" } ?? file.path)
                    .font(Typeface.sectionLabel)
                    .foregroundStyle(Palette.textMuted)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(file.diffs.indices, id: \.self) { index in
                    DiffView(diff: file.diffs[index], open: true, syntax: nil, compact: true)
                        .padding(.vertical, Theme.Space.xxs)
                        .background(Palette.windowBackground)
                        .clipShape(shape)
                        .overlay(shape.strokeBorder(Palette.border))
                }
            }
            .padding(Theme.Space.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
