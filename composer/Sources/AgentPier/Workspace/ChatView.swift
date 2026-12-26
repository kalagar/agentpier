import SwiftUI

private typealias Palette = Theme.Palette

struct ChatView: View {
    let chat: any AgentChat
    let agent: AgentID
    let directory: String
    @Binding var draft: String
    @Binding var suggestion: String?
    /// Opens a new chat when this conversation cannot continue.
    let onNewChat: () -> Void
    @FocusState private var focused: Bool
    /// False for sessions hidden behind the selected one.
    @Environment(\.isEnabled) private var active

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.Space.sm) {
                    ForEach(chat.items) { item in
                        row(item)
                    }
                    if chat.busy && chat.approvals.isEmpty {
                        HStack(spacing: Theme.Space.xs) {
                            ProgressView().controlSize(.small)
                            Text("Working…").font(Theme.Typeface.secondary).foregroundStyle(Palette.textSecondary)
                        }
                    }
                }
                .padding(Theme.Space.lg)
                .frame(maxWidth: 820, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .defaultScrollAnchor(.bottom)

            VStack(spacing: Theme.Space.xs) {
                if let request = chat.approvals.first {
                    ApprovalCard(chat: chat, request: request, accent: agent.accent).id(request.id)
                }
                SuggestionMenu(text: $draft, agent: agent, directory: directory, focused: active && !chat.ended)
                inputBar
                if agent.provider == .codex && !chat.ended {
                    Label(CodexChat.permissionNote, systemImage: "lock.open")
                        .font(Theme.Typeface.secondary)
                        .foregroundStyle(Palette.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Theme.Space.xs)
                }
            }
            .padding(Theme.Space.md)
            .frame(maxWidth: 820)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.windowBackground)
        .onAppear(perform: takeFocus)
        .onChange(of: active, takeFocus)
    }

    /// Focusing a field selects its text, and the next key would replace an
    /// unsent draft. So this moves the cursor to the end.
    private func takeFocus() {
        guard active else { return }
        focused = true
        guard !draft.isEmpty else { return }
        Task {
            // SwiftUI moves the focus later, on a slow start much later.
            for _ in 0..<100 where active {
                try? await Task.sleep(for: .milliseconds(20))
                for case let editor as NSTextView in NSApp.windows.map(\.firstResponder)
                where editor.isFieldEditor && editor.string == draft && editor.selectedRange().length == (draft as NSString).length {
                    editor.moveToEndOfDocument(nil)
                    return
                }
            }
        }
    }

    @ViewBuilder
    private func row(_ item: ChatItem) -> some View {
        switch item.kind {
        case .user:
            Text(item.text)
                .textSelection(.enabled)
                .padding(Theme.Space.sm)
                .background(Palette.selection, in: RoundedRectangle(cornerRadius: Theme.Radius.popover))
                .frame(maxWidth: .infinity, alignment: .trailing)
        case .assistant:
            MarkdownText(text: item.text)
        case .tool:
            ToolCard(item: item)
        case .notice:
            Text(item.text)
                .font(Theme.Typeface.secondary)
                .foregroundStyle(Palette.warning)
                .textSelection(.enabled)
        case .stopped:
            HStack(spacing: Theme.Space.sm) {
                Rectangle().fill(Palette.divider).frame(height: 1)
                Text(item.text)
                    .font(Theme.Typeface.secondary)
                    .foregroundStyle(Palette.textMuted)
                    .layoutPriority(1)
                Rectangle().fill(Palette.divider).frame(height: 1)
            }
            // With the list's spacing, Figma's 32 points above and below.
            .padding(.vertical, Theme.Space.xl - Theme.Space.sm)
        case .info:
            NoticeBox(text: item.text) { EmptyView() }
        case .gone:
            NoticeBox(text: item.text) {
                Button("New Chat", action: onNewChat).buttonStyle(AccountButtonStyle(agent: agent))
            }
        }
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: Theme.Space.xs) {
            TextField("Message \(agent.label)", text: $draft,
                      prompt: Text(chat.ended ? "Session ended" : suggestion == nil ? "Message \(agent.label)" : ""),
                      axis: .vertical)
                .textFieldStyle(.plain)
                .font(Theme.Typeface.body)
                .lineLimit(1...8)
                .focused($focused)
                // Return sends; Option-Return inserts a new line.
                .onSubmit(send)
                .onKeyPress(keys: [.tab], phases: .down, action: acceptSuggestion)
                .disabled(chat.ended)
                .overlay(alignment: .leading) {
                    if let suggestion { SuggestionHint(text: suggestion) }
                }
                .onReceive(NotificationCenter.default.publisher(for: NSText.didChangeNotification)) { _ in dropWhileComposing() }
                .onChange(of: suggestion, dropWhileComposing)
            Button("Dictate", systemImage: "mic") {
                NSApp.sendAction(Selector(("startDictation:")), to: nil, from: nil)
            }
            .disabled(chat.ended)
            .help("Dictate")
            if chat.busy {
                Button("Stop", systemImage: "stop.circle.fill", action: chat.interrupt)
            } else {
                Button("Send", systemImage: "arrow.up.circle.fill", action: send)
                    .disabled(chat.ended || draft.isEmpty)
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .imageScale(.large)
        .tint(agent.accent)
        .padding(Theme.Space.sm)
        .background(Palette.composerBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.composer))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.composer).stroke(Palette.border))
    }

    /// An accent or dictation in progress is not in `draft` yet.
    private func dropWhileComposing() {
        if focused, suggestion != nil, let editor = NSApp.keyWindow?.firstResponder as? NSTextView,
           editor.isFieldEditor, editor.hasMarkedText() { suggestion = nil }
    }

    /// Types the suggestion, so the cursor is at its end and Undo works.
    private func acceptSuggestion(_ key: KeyPress) -> KeyPress.Result {
        guard key.modifiers.isDisjoint(with: [.command, .option, .control, .shift]), let suggestion,
              let editor = NSApp.keyWindow?.firstResponder as? NSTextView, editor.isFieldEditor else { return .ignored }
        editor.insertText(suggestion, replacementRange: editor.selectedRange())
        return .handled
    }

    private func send() {
        // Not taken while the chat loads or cannot run; keep the text for later.
        if chat.send(draft) { draft = "" } else if !draft.isEmpty { NSSound.beep() }
    }
}

/// Figma's "Line" in the message box: a suggested message and how to take it.
private struct SuggestionHint: View {
    let text: String

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            Text(text).font(Theme.Typeface.body).truncationMode(.tail)
            HStack(spacing: 6) {
                Text("tab")
                    .font(Theme.Typeface.key)
                    .foregroundStyle(Palette.textSecondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Palette.popoverBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.key))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.key).strokeBorder(Palette.border))
                Text("to accept").font(Theme.Typeface.secondary)
            }
            .fixedSize()
        }
        .foregroundStyle(Palette.textPlaceholder)
        .lineLimit(1)
        .allowsHitTesting(false)
    }
}

/// Figma's "Notice": a quiet message in the conversation.
private struct NoticeBox<Action: View>: View {
    let text: String
    @ViewBuilder let action: Action

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "info.circle").font(.system(size: 14)).frame(width: 16, height: 16)
            Text(text)
                .font(Theme.Typeface.secondary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            action
        }
        .foregroundStyle(Palette.textSecondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Palette.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Palette.border))
    }
}

/// Figma's small "Account" button: the main action in a session.
private struct AccountButtonStyle: ButtonStyle {
    let agent: AgentID

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Typeface.secondary.weight(.medium))
            .foregroundStyle(agent.onAccent)
            .padding(.horizontal, Theme.Space.sm)
            .frame(height: 28)
            .background(agent.accent, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Paragraphs with inline Markdown, plus fenced code in its own box.
/// ponytail: no tables or nested lists; add a Markdown package if they matter.
private struct MarkdownText: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            ForEach(Array(text.components(separatedBy: "```").enumerated()), id: \.offset) { index, part in
                if index % 2 == 1 {
                    // The first line of a fence is the language name.
                    CodeBox(text: part.drop { $0 != "\n" }.trimmingCharacters(in: .newlines))
                } else if !part.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(Self.inline(part.trimmingCharacters(in: .newlines)))
                        .font(Theme.Typeface.body)
                        .lineSpacing(3)
                        .textSelection(.enabled)
                }
            }
        }
        .foregroundStyle(Palette.textPrimary)
        .tint(Palette.focus) // links
    }

    private static func inline(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
}

private struct CodeBox: View {
    let text: String
    var color = Palette.textPrimary

    var body: some View {
        // ponytail: long output is cut; the full text is in Claude's transcript.
        Text(text.count > 4000 ? text.prefix(4000) + "\n…" : text[...])
            .font(Theme.Typeface.path)
            .foregroundStyle(color)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Space.xs)
            .background(Palette.sidebarBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
    }
}

/// What a tool is about to do, or did: command, file, or diff.
private struct ToolDetail: View {
    let input: [String: Any]

    var body: some View {
        if let command = input["command"] as? String {
            CodeBox(text: command)
        } else if let old = input["old_string"] as? String, let new = input["new_string"] as? String {
            CodeBox(text: old, color: Palette.error)
            CodeBox(text: new, color: Palette.success)
        } else if let content = input["content"] as? String {
            CodeBox(text: content, color: Palette.success)
        } else if let plan = input["plan"] as? String {
            MarkdownText(text: plan)
        } else if !input.isEmpty,
                  let data = try? JSONSerialization.data(withJSONObject: input, options: [.prettyPrinted, .sortedKeys]) {
            CodeBox(text: String(decoding: data, as: UTF8.self))
        }
    }

    static func summary(_ input: [String: Any]) -> String {
        for key in ["file_path", "description", "command", "pattern", "url", "query", "skill"] {
            if let value = input[key] as? String { return value }
        }
        return ""
    }
}

private struct ToolCard: View {
    let item: ChatItem
    @State private var open = false

    var body: some View {
        DisclosureGroup(isExpanded: $open) {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                ToolDetail(input: item.input)
                if let output = item.output, !output.isEmpty {
                    CodeBox(text: output, color: item.failed ? Palette.error : Palette.textSecondary)
                }
            }
            .padding(.top, Theme.Space.xs)
        } label: {
            HStack(spacing: Theme.Space.xs) {
                Image(systemName: item.output == nil ? "circle.dotted" : item.failed ? "xmark.circle" : "checkmark.circle")
                    .foregroundStyle(item.failed ? Palette.error : item.output == nil ? Palette.textSecondary : Palette.success)
                Text(item.toolName).font(Theme.Typeface.controlMedium)
                Text(ToolDetail.summary(item.input))
                    .font(Theme.Typeface.path)
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(Theme.Space.xs)
        .background(Palette.elevated.opacity(0.5), in: RoundedRectangle(cornerRadius: Theme.Radius.control))
    }
}

private struct ApprovalCard: View {
    let chat: any AgentChat
    let request: ApprovalRequest
    let accent: Color
    @State private var answers: [String: String] = [:]

    private var questions: [[String: Any]] {
        request.toolName == "AskUserQuestion" ? request.input["questions"] as? [[String: Any]] ?? [] : []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            if questions.isEmpty {
                Text("Allow \(request.toolName)?").font(Theme.Typeface.controlMedium)
                Text(ToolDetail.summary(request.input))
                    .font(Theme.Typeface.path)
                    .foregroundStyle(Palette.textSecondary)
                ScrollView { VStack(alignment: .leading) { ToolDetail(input: request.input) } }
                    .frame(maxHeight: 220)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    Button("Deny") { chat.deny(request) }
                    if !request.suggestions.isEmpty {
                        Button("Always Allow") { chat.allow(request, always: true, answers: nil) }
                    }
                    Button("Allow") { chat.allow(request, always: false, answers: nil) }.buttonStyle(.borderedProminent)
                }
            } else {
                ForEach(Array(questions.enumerated()), id: \.offset) { _, question in
                    questionView(question)
                }
                HStack {
                    Spacer()
                    Button("Skip") { chat.deny(request) }
                    Button("Answer") { chat.allow(request, always: false, answers: answers) }
                        .buttonStyle(.borderedProminent)
                        .disabled(answers.values.filter { !$0.isEmpty }.count < questions.count)
                }
            }
        }
        .tint(accent)
        .padding(Theme.Space.sm)
        .background(Palette.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.popover))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.popover).stroke(accent))
    }

    @ViewBuilder
    private func questionView(_ question: [String: Any]) -> some View {
        let title = question["question"] as? String ?? ""
        let multiple = question["multiSelect"] as? Bool ?? false
        let labels = (question["options"] as? [[String: Any]] ?? []).compactMap { $0["label"] as? String }
        let chosen = (answers[title] ?? "").components(separatedBy: ", ").filter { !$0.isEmpty }

        Text(title).font(Theme.Typeface.heading)
        ForEach(labels, id: \.self) { label in
            Button(label, systemImage: chosen.contains(label) ? "checkmark.circle.fill" : "circle") {
                if !multiple { answers[title] = label; return }
                let next = chosen.contains(label) ? chosen.filter { $0 != label } : chosen + [label]
                answers[title] = next.joined(separator: ", ")
            }
            .buttonStyle(.borderless)
        }
        TextField("Or type your own answer", text: Binding(
            get: { labels.contains(where: chosen.contains) ? "" : answers[title] ?? "" },
            set: { answers[title] = $0 }))
    }
}
