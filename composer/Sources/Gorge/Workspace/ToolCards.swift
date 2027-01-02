import SwiftUI

private typealias Palette = Theme.Palette
private typealias Typeface = Theme.Typeface

/// Edits, commands, reads and searches of an agent. Other tools have `ToolCard`.
struct ActivityView: View {
    let row: ChatRow
    let folder: String

    var body: some View {
        let item = row.items[0]
        if !row.looks.isEmpty {
            LooksRow(looks: row.looks, running: row.running, folder: folder)
        } else {
            switch item.activity {
            case .edits(let edits):
                VStack(spacing: Theme.Space.sm) {
                    ForEach(edits.indices, id: \.self) { EditCard(edit: edits[$0], state: item.state, folder: folder) }
                }
            case .command(let command):
                CommandCard(title: "Run \(command)", output: item.output ?? "", state: item.state)
            // A read that failed or was stopped.
            case .looks(let looks):
                if let command = item.input["command"] as? String {
                    CommandCard(title: "Run \(Shell.unwrapped(command))", output: item.output ?? "", state: item.state)
                } else {
                    let names = Look.distinct(looks, in: folder).map(\.name).joined(separator: ", ")
                    CommandCard(title: "\(looks[0].kind.failedVerb) \(names)", icon: looks[0].kind == .searched ? "magnifyingglass" : "doc.text",
                                output: item.output ?? "", state: item.state)
                }
            case nil:
                EmptyView()
            }
        }
    }
}

private extension Look.Kind {
    /// It did not happen, so not in the past.
    var failedVerb: String {
        switch self {
        case .read: "Read"
        case .searched: "Search"
        case .listed: "List"
        }
    }
}

private extension View {
    /// Figma's "Tool Card" and "Edit Card".
    func card() -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.send)
        return background(Palette.elevated).clipShape(shape).overlay(shape.strokeBorder(Palette.border))
    }
}

/// Figma's "Status" on a tool card.
private struct ToolStateLabel: View {
    let state: ToolState

    var body: some View {
        HStack(spacing: 6.zoomed) {
            Group {
                switch state {
                case .running: ProgressView().controlSize(.mini).zoomedControl()
                case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.success)
                case .failed: Image(systemName: "exclamationmark.circle.fill")
                case .stopped: Image(systemName: "stop.circle")
                }
            }
            .font(Theme.font(12))
            .frame(width: 13.zoomed, height: 13.zoomed)
            .accessibilityHidden(true)
            Text(label).font(Typeface.caption)
        }
        .foregroundStyle(state == .failed ? Palette.error : state == .stopped ? Palette.textMuted : Palette.textSecondary)
        .fixedSize()
    }

    private var label: String {
        switch state {
        case .running: "Running"
        case .done: "Done"
        case .failed: "Failed"
        case .stopped: "Stopped"
        }
    }
}

/// Shows the rest of a long diff or output, or hides it again.
private struct MoreButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Typeface.secondary)
                .foregroundStyle(Palette.textMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14.zoomed)
                .padding(.vertical, 6.zoomed)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: Edits

private struct EditCard: View {
    let edit: FileEdit
    let state: ToolState
    let folder: String
    @State private var open = false

    private var title: String {
        let path = edit.path.path(in: folder)
        if let target = edit.movedTo { return "Rename \(path) → \(target.path(in: folder))" }
        return "\(edit.deleted ? "Delete" : "Edit") \(path)"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Theme.Space.xs) {
                Image(systemName: "square.and.pencil")
                    .font(Theme.font(12))
                    .foregroundStyle(Palette.textSecondary)
                    .frame(width: 15.zoomed, height: 15.zoomed)
                    .accessibilityHidden(true)
                Text(title)
                    .font(Typeface.path.weight(.medium))
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                    .help(title)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if state != .done {
                    ToolStateLabel(state: state)
                } else if let diff = edit.diff {
                    if diff.added > 0 { Text(verbatim: "+\(diff.added)").foregroundStyle(Palette.success).fixedSize() }
                    if diff.removed > 0 { Text(verbatim: "−\(diff.removed)").foregroundStyle(Palette.error).fixedSize() }
                }
            }
            .font(Typeface.path)
            .padding(.horizontal, 14.zoomed)
            .padding(.vertical, Theme.Space.xs)
            if let diff = edit.diff {
                Rectangle().fill(Palette.border).frame(height: 1)
                DiffView(diff: diff, open: open, syntax: CodeSyntax.named(((edit.movedTo ?? edit.path) as NSString).pathExtension))
                    .padding(.vertical, 6.zoomed)
                if diff.hidden > 0 {
                    MoreButton(title: open ? "Show less" : "Show \(diff.hidden) more line\(diff.hidden == 1 ? "" : "s")") { open.toggle() }
                }
            }
        }
        .card()
    }
}

private struct DiffView: View {
    let diff: FileDiff
    let open: Bool
    let syntax: CodeSyntax?

    var body: some View {
        // Figma's 20 points hold two digits. Without numbers, only a gap needs room.
        let width = max(diff.highest == 0 ? 8 : 20, CGFloat(String(diff.highest).count) * 7.5).zoomed
        // Lazy, because a new file can have thousands of lines.
        LazyVStack(spacing: 0) {
            ForEach(0..<(open ? diff.lines.count : diff.cut), id: \.self) { index in
                DiffLine(line: diff.lines[index], width: width, syntax: syntax)
            }
        }
    }
}

private struct DiffLine: View {
    let line: FileDiff.Line
    let width: CGFloat
    let syntax: CodeSyntax?
    /// ponytail: a longer line is cut, such as in a minified file; make it
    /// several texts if somebody has to read one.
    private static let longest = 4000

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(verbatim: line.kind == .gap ? "⋯" : line.number == 0 ? "" : "\(line.number)")
                .foregroundStyle(Palette.textMuted)
                .lineLimit(1)
                .frame(width: width, alignment: .trailing)
                .padding(.trailing, Theme.Space.sm)
                .accessibilityLabel(line.kind == .gap ? "Unchanged lines" : line.number == 0 ? "" : "Line \(line.number)")
            Text(sign)
                .foregroundStyle(line.kind == .added ? Palette.success : Palette.error)
                .frame(width: 16.zoomed, alignment: .leading)
                .accessibilityLabel(line.kind == .added ? "Added" : line.kind == .removed ? "Removed" : "")
            // ponytail: a line with Persian has no code colours.
            DirectedText(text: line.text.count > Self.longest ? line.text.prefix(Self.longest) + "…" : line.text, shown: Text(text),
                         font: Theme.Typeface.code(12), color: line.kind == .added ? Palette.textPrimary : line.kind == .removed ? Palette.error : Palette.textSecondary, code: true)
                .lineSpacing(4.zoomed)
                .foregroundStyle(line.kind == .added ? Palette.textPrimary : line.kind == .removed ? Palette.error : Palette.textSecondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(Typeface.path)
        .frame(minHeight: 19.zoomed)
        .padding(.horizontal, Theme.Space.sm)
        .background(line.kind == .added ? Palette.addedTint : line.kind == .removed ? Palette.removedTint : .clear)
    }

    private var sign: String {
        switch line.kind {
        case .added: "+"
        case .removed: "−"
        case .same, .gap: ""
        }
    }

    /// Only added lines have the colours of code, as in Figma.
    private var text: AttributedString {
        let plain = line.text.count > Self.longest ? line.text.prefix(Self.longest) + "…" : line.text
        var text = AttributedString(plain)
        guard line.kind == .added, let syntax else { return text }
        _ = syntax.find(in: plain, from: 0) { kind, range in
            if let range = Range(range, in: text) { text[range].foregroundColor = Color(nsColor: MarkdownStyle.color(kind)) }
        }
        return text
    }
}

// MARK: Commands

private struct CommandCard: View {
    let title: String
    var icon = "apple.terminal"
    let output: String
    let state: ToolState
    @State private var open = false

    var body: some View {
        let tail = state == .failed && !open ? ToolActivity.tail(output) : (text: output[...], earlier: 0)
        let empty = output.allSatisfy(\.isWhitespace)
        VStack(spacing: 0) {
            Button { open.toggle() } label: {
                HStack(alignment: .firstTextBaseline, spacing: 10.zoomed) {
                    Image(systemName: icon)
                        .font(Theme.font(12))
                        .foregroundStyle(Palette.textSecondary)
                        .frame(width: 15.zoomed)
                        .accessibilityHidden(true)
                    Text(title)
                        .font(Typeface.path)
                        .foregroundStyle(Palette.textPrimary)
                        .lineLimit(open ? nil : 1)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ToolStateLabel(state: state)
                }
                .padding(.horizontal, 14.zoomed)
                .padding(.vertical, 10.zoomed)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(open ? "Hides the output" : "Shows the full command and its output")
            if !empty, open || state == .failed {
                VStack(spacing: 0) {
                    if tail.earlier > 0 {
                        MoreButton(title: "Show \(tail.earlier) earlier line\(tail.earlier == 1 ? "" : "s")") { open = true }
                    }
                    // One very high text would be slow.
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(String(tail.text).trimmingCharacters(in: .newlines).inParts.enumerated()), id: \.offset) { _, part in
                            DirectedText(text: part, font: Theme.Typeface.code(12), color: state == .failed ? Palette.error : Palette.textSecondary, code: true)
                                .font(Typeface.path)
                                .lineSpacing(3.zoomed)
                                .foregroundStyle(state == .failed ? Palette.error : Palette.textSecondary)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, 14.zoomed)
                    .padding(.top, tail.earlier > 0 ? 0 : 10.zoomed)
                    .padding(.bottom, 10.zoomed)
                    if open, state == .failed, ToolActivity.tail(output).earlier > 0 { MoreButton(title: "Show less") { open = false } }
                }
                .background(Palette.sidebarBackground)
            }
        }
        .card()
    }
}

// MARK: Reads and searches

private struct LooksRow: View {
    let looks: [Look]
    let running: Bool
    let folder: String
    @State private var open = false

    var body: some View {
        let looks = Look.distinct(looks, in: folder)
        VStack(alignment: .leading, spacing: 0) {
            Button { open.toggle() } label: {
                HStack(spacing: Theme.Space.xs) {
                    Group {
                        if running {
                            ProgressView().controlSize(.mini).zoomedControl().accessibilityLabel("Running")
                        } else {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.success).accessibilityLabel("Done")
                        }
                    }
                    .frame(width: 15.zoomed, height: 15.zoomed)
                    Text(Look.summary(looks))
                    if Theme.isTerminal { Text(running ? "· Running" : "· Done").accessibilityHidden(true) }
                    Image(systemName: "chevron.right")
                        .font(Theme.font(10, .medium))
                        .rotationEffect(.degrees(open ? 90 : 0))
                        .frame(width: 15.zoomed, height: 15.zoomed)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 10.zoomed)
                .padding(.vertical, 6.zoomed)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if open {
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    ForEach(looks, id: \.self) { look in
                        HStack(alignment: .firstTextBaseline, spacing: 6.zoomed) {
                            Text(look.kind.rawValue)
                            Text(look.name)
                                .font(Typeface.path)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.leading, 33.zoomed)
                .padding(.bottom, 6.zoomed)
            }
        }
        .font(Typeface.secondary)
        .foregroundStyle(Palette.textSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
