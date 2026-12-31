import SwiftUI

private typealias Palette = Theme.Palette

/// A side chat tab: Figma's "Side questions" and "Ask".
struct SideChatView: View {
    let tab: SideTab
    @Bindable var chat: SideChat
    let agent: AgentID
    let panel: SidePanel
    var directory: String?

    private enum Part { case box, content }
    @FocusState private var focus: Part?

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if chat.exchanges.isEmpty {
                    PanelMessage(
                        icon: SideTab.Kind.sideChat.icon, title: "Ask about this chat",
                        text: "\(agent.provider.name) answers with this conversation in mind and keeps working in the chat.")
                } else {
                    questions
                }
            }
            .contentShape(Rectangle())
            .focusable()
            .focusEffectDisabled()
            .focused($focus, equals: .content)
            .simultaneousGesture(TapGesture().onEnded { focus = .content })
            if let directory {
                KeyWarning(agent: agent, directory: directory).padding(.horizontal, 14.zoomed)
            }
            ask
        }
        // So that ⌘W means this tab.
        .onChange(of: focus) {
            if focus != nil { panel.focusedContent = tab.id } else if panel.focusedContent == tab.id { panel.focusedContent = nil }
        }
        // A step later: the box cannot take it while the panel is still opening.
        .onChange(of: panel.focusRequests, initial: true) {
            if panel.takesFocus(tab) { DispatchQueue.main.async { focus = .box } }
        }
        .onDisappear { if panel.focusedContent == tab.id { panel.focusedContent = nil } }
    }

    private var questions: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14.zoomed) {
                ForEach(chat.exchanges) { exchange in
                    MessageBubble { DirectedText(text: exchange.question, font: Theme.Typeface.text(14, Theme.isTerminal ? .bold : .regular), hugs: true).textSelection(.enabled) }
                    if let answer = exchange.answer {
                        MarkdownText(text: answer)
                    } else if let failure = exchange.failure {
                        VStack(alignment: .leading, spacing: 10.zoomed) {
                            Text("No answer: \(failure)")
                                .font(Theme.Typeface.control)
                                .foregroundStyle(Palette.error)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                            if exchange.id == chat.exchanges.last?.id { PushButton(title: "Ask Again", action: chat.askAgain) }
                        }
                    } else {
                        HStack(spacing: 6.zoomed) {
                            ProgressView().controlSize(.small).zoomedControl()
                            Text("Working").font(Theme.Typeface.caption).foregroundStyle(Palette.textSecondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .padding(14.zoomed)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .defaultScrollAnchor(.bottom)
        .defaultScrollAnchor(.top, for: .alignment)
        // Or the panel grows to the length of an answer on one line.
        .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity)
    }

    private var ask: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.popover)
        let ready = !chat.busy && !chat.draft.allSatisfy(\.isWhitespace)
        return VStack(spacing: Theme.Space.xs) {
            HStack(alignment: .bottom, spacing: Theme.Space.xs) {
                TextField("Ask a side question", text: $chat.draft,
                          prompt: Text("Ask a side question").foregroundStyle(Palette.textPlaceholder), axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...8)
                    .font(Theme.Typeface.body)
                    .foregroundStyle(Palette.textPrimary)
                    .tint(agent.accent)
                    .focused($focus, equals: .box)
                    .onSubmit(send)
                    .padding(.vertical, 5.zoomed)
                    .background(CommandReturnNewLine(active: focus == .box))
                Button("Send", systemImage: "arrow.up", action: send)
                    .labelStyle(.iconOnly)
                    .buttonStyle(BoxButtonStyle(tint: ready ? agent.onAccent : Palette.textMuted,
                                                fill: ready ? agent.accent : Palette.popoverBackground))
                    .disabled(!ready)
                    .help("Send (↩)")
            }
            .padding(.leading, 13.zoomed)
            .padding(.trailing, 7.zoomed)
            .padding(.vertical, 7.zoomed)
            .background(Palette.composerBackground, in: shape)
            .overlay(shape.strokeBorder(focus == .box ? Palette.focus : Palette.borderStrong))
            .contentShape(shape)
            .onTapGesture { focus = .box }
            Text("Answers only. Not added to the chat.").font(Theme.Typeface.caption).foregroundStyle(Palette.textMuted)
        }
        .padding(.horizontal, 14.zoomed)
        .padding(.top, Theme.Space.xs)
        .padding(.bottom, 16.zoomed)
    }

    private func send() {
        if chat.send(chat.draft) { chat.draft = "" } else if !chat.draft.allSatisfy(\.isWhitespace) { NSSound.beep() }
        focus = .box
    }
}

/// A text field has no ⌘Return of its own.
private struct CommandReturnNewLine: NSViewRepresentable {
    /// The field of this view has the keyboard.
    var active: Bool

    func makeNSView(context: Context) -> Catcher { Catcher() }
    func updateNSView(_ view: Catcher, context: Context) { view.active = active }

    final class Catcher: NSView {
        var active = false

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            // The keypad's Enter also carries a keypad flag.
            guard active, event.modifierFlags.intersection([.command, .shift, .option, .control]) == .command,
                  event.keyCode == 36 || event.keyCode == 76,
                  let field = window?.firstResponder as? NSTextView else { return super.performKeyEquivalent(with: event) }
            if !field.hasMarkedText() { field.insertNewlineIgnoringFieldEditor(nil) }
            return true
        }
    }
}
