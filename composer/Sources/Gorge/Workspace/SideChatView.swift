import SwiftUI

private typealias Palette = Theme.Palette

/// A side chat tab: Figma's "Side questions" and "Ask".
struct SideChatView: View {
    let tab: SideTab
    @Bindable var chat: SideChat
    let agent: AgentID
    let panel: SidePanel
    var directory: String?

    @FocusState private var contentFocused: Bool
    @State private var boxFocused = false
    /// Raised to give the box the keyboard.
    @State private var boxRequests = 0
    @State private var height: CGFloat = 0
    @State private var composing = false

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
            .focused($contentFocused)
            .simultaneousGesture(TapGesture().onEnded { contentFocused = true })
            if let directory {
                KeyWarning(agent: agent, directory: directory).padding(.horizontal, 14.zoomed)
            }
            ask
        }
        // So that ⌘W means this tab.
        .onChange(of: contentFocused || boxFocused) { _, focused in
            if focused { panel.focusedContent = tab.id } else if panel.focusedContent == tab.id { panel.focusedContent = nil }
        }
        // A step later: the box cannot take it while the panel is still opening.
        .onChange(of: panel.focusRequests, initial: true) {
            if panel.takesFocus(tab) { DispatchQueue.main.async { boxRequests += 1 } }
        }
        .onDisappear { if panel.focusedContent == tab.id { panel.focusedContent = nil } }
    }

    private var questions: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14.zoomed) {
                ForEach(chat.exchanges) { exchange in
                    MessageBubble { DirectedText(text: exchange.question, font: Theme.Typeface.text(14, Theme.isTerminal ? .bold : .regular), hugs: true, links: true).textSelection(.enabled) }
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
                editor
                Button("Send", systemImage: "arrow.up", action: send)
                    .labelStyle(.iconOnly)
                    .buttonStyle(BoxButtonStyle(tint: ready ? Theme.isFoobar ? Theme.onBrand : agent.onAccent : Palette.textMuted,
                                                fill: ready ? agent.accent : Palette.popoverBackground,
                                                gradient: ready ? Theme.brandFill : nil))
                    .disabled(!ready)
                    .help("Send (↩)")
            }
            .padding(.leading, 13.zoomed)
            .padding(.trailing, 7.zoomed)
            .padding(.vertical, 7.zoomed)
            .background(Palette.composerBackground, in: shape)
            .overlay(shape.strokeBorder(boxFocused ? Palette.focus : Palette.borderStrong))
            .contentShape(shape)
            .onTapGesture { boxRequests += 1 }
            Text("Answers only. Not added to the chat.").font(Theme.Typeface.caption).foregroundStyle(Palette.textMuted)
        }
        .padding(.horizontal, 14.zoomed)
        .padding(.top, Theme.Space.xs)
        .padding(.bottom, 16.zoomed)
    }

    private func send() {
        if Voice.shared.holdSend(chat.draft) { return }
        if chat.send(chat.draft) { chat.draft = "" } else if !chat.draft.allSatisfy(\.isWhitespace) { NSSound.beep() }
        boxRequests += 1
    }

    /// The message box of a chat, so that a link can be pasted onto words.
    private var editor: some View {
        let line = NSLayoutManager().defaultLineHeight(for: Theme.Typeface.message)
        return PromptEditor(text: $chat.draft, height: $height, isFocused: $boxFocused,
                            scale: Zoom.shared.scale, accent: NSColor(agent.accent), focusToken: boxRequests,
                            onSubmit: {}, onCancel: {},
                            chat: .init(label: "Ask a side question", onReturn: send, onEscape: {}, completion: { nil },
                                        onArrow: { _ in .moveCursor }, composing: $composing),
                            takesFocus: false)
            .frame(height: min(max(height, line), 8 * line))
            .overlay(alignment: .leading) {
                if chat.draft.isEmpty && !composing {
                    Text("Ask a side question")
                        .font(Theme.Typeface.body)
                        .foregroundStyle(Palette.textPlaceholder)
                        .lineLimit(1)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 5.zoomed)
    }
}
