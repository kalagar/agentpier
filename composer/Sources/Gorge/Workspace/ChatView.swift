import SwiftUI
import UniformTypeIdentifiers

private typealias Palette = Theme.Palette

struct ChatView: View {
    let chat: DeferredChat
    let agent: AgentID
    /// Model and effort.
    var choices: [String] = []
    let directory: String
    var voice = VoiceChoice()
    var switcher: FolderActions?
    @Binding var draft: String
    @Binding var attachments: [Attachment]
    @Binding var skills: [Skill]
    @Binding var suggestion: String?
    /// The draft is an earlier message, unchanged.
    let recalled: Bool
    let onArrow: (_ up: Bool) -> Session.Recall
    let onAttach: @MainActor ([Attachment.Source]) -> Void
    /// Opens a new chat when this conversation cannot continue.
    let onNewChat: () -> Void
    /// Shows the account's usage, instead of sending `/usage`.
    var onUsage: () -> Void = {}
    var onMcp: () -> Void = {}
    var onTasks: () -> Void = {}
    var onSignIn: () -> Void = {}
    /// Opens a new chat that continues from a message.
    var onFork: (ChatItem) -> Void = { _ in }
    /// A prompt from the chat beside this one.
    var incoming: IncomingPrompt?
    var onIncoming: (_ start: Bool) -> Void = { _ in }
    @Environment(\.paneFocused) private var focused
    /// Raised to put the cursor in the message box.
    @State private var focusToken = 0
    @State private var draftHeight: CGFloat = 17
    @State private var composing = false
    @State private var link = EditorLink()
    /// Files are over the message box.
    @State private var dropTargeted = false
    /// How often the window came back, perhaps with a card.
    @State private var returns = 0
    @State private var choosesPermission = false
    /// False for sessions hidden behind the selected one.
    @Environment(\.isEnabled) private var active
    @State private var height: CGFloat = .infinity
    /// Of the message box with its note, and of the suggestion list.
    @State private var inputHeight: CGFloat = 0
    @State private var listHeight: CGFloat = 0
    @State private var place = TranscriptPlace()
    @State private var position = ScrollPosition()

    /// What is left above the message box, which keeps its own height, without
    /// the padding and the gaps between the parts.
    private var room: CGFloat { height - inputHeight - 48.zoomed }
    /// The list leaves a card its smallest height; the card takes the rest.
    private var listRoom: CGFloat { max(36.zoomed, room - (chat.approvals.isEmpty ? 0 : 80.zoomed)) }
    private var cardRoom: CGFloat { max(80.zoomed, room - listHeight) }

    /// The message box scrolls after 8 lines, or fewer in a small window at a
    /// large zoom, where a card still needs room above it.
    private var maxDraftHeight: CGFloat {
        let line = NSLayoutManager().defaultLineHeight(for: Theme.Typeface.message)
        return line * min(max(height * 0.3 / line, 1), 8).rounded(.down)
    }

    var body: some View {
        let rows = ChatRow.rows(chat.items)
        // Of the turn that is working now.
        let turn = chat.busy ? chat.items.lastIndex { $0.kind == .user } ?? 0 : chat.items.endIndex
        let tasks = ChatRow.rows(Array(chat.items[turn...])).filter(\.isTask)
        return VStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.isTerminal ? Theme.Space.sm : Theme.Space.md) {
                    ForEach(rows.filter { !$0.isTask }) { shown in
                        row(shown)
                            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(TranscriptPlace.space)) } action: {
                                place.rows[shown.id] = $0
                            }
                            .onDisappear { place.rows[shown.id] = nil } // no longer kept up to date
                    }
                    // A question does not stop Codex; every card stops Claude.
                    if chat.busy && chat.approvals.allSatisfy({ agent.provider == .codex && $0.isQuestion }) {
                        WorkingRow(files: Array(chat.items[turn...]).workingFiles(in: directory))
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, Theme.isTerminal ? Theme.Space.md : Theme.Space.lg)
                .padding(.top, Theme.isTerminal ? Theme.Space.sm : Theme.Space.md)
                // Room for the tasks button, so that it does not cover the last row.
                .padding(.bottom, tasks.isEmpty ? Theme.Space.lg : 48.zoomed)
                .frame(maxWidth: Theme.isTerminal ? .infinity : 808.zoomed, alignment: .leading)
                .frame(maxWidth: .infinity)
                .coordinateSpace(.named(TranscriptPlace.space))
            }
            .defaultScrollAnchor(.bottom)
            .defaultScrollAnchor(.top, for: .alignment) // A short chat starts at the top.
            // Claude's list is read for the menu anyway; Codex's is needed for sent `$skill`s.
            .task(id: agent.provider == .codex && chat.items.contains { $0.kind == .user && $0.text.contains("$") }) {
                guard agent.provider == .codex, chat.items.contains(where: { $0.kind == .user && $0.text.contains("$") }) else { return }
                _ = await SuggestionCatalog.load(agent: agent, directory: directory, inLauncher: false)
            }
            .scrollPosition($position)
            .onScrollGeometryChange(for: ScrollGeometry.self) { $0 } action: { old, new in
                place.scroll = new
                // A card or a longer draft took room from the chat; its end stays in view.
                if new.containerSize.height != old.containerSize.height, old.visibleRect.maxY >= old.contentSize.height - 2,
                   new.visibleRect.maxY < new.contentSize.height - 2 {
                    position.scrollTo(edge: .bottom)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: Zoom.willChange)) { _ in place.hold() }
            .onChange(of: Zoom.shared.percent, keepPlace)
            .onChange(of: Theme.Choice.shared.typeKey, keepPlace)
            .overlay(alignment: .bottom) {
                if !tasks.isEmpty { TasksButton(count: tasks.count, running: tasks.count(where: \.running), action: onTasks) }
            }

            VStack(spacing: Theme.Space.xs) {
                if let request = chat.approvals.first {
                    // Scrolls as a whole where even its buttons have no room.
                    ScrollView {
                        if request.isQuestion {
                            QuestionCard(chat: chat, request: request, agent: agent, room: max(80.zoomed, cardRoom - 90.zoomed))
                        } else {
                            ApprovalCard(chat: chat, request: request, agent: agent, room: max(80.zoomed, cardRoom - 125.zoomed))
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(maxHeight: cardRoom)
                    .fixedSize(horizontal: false, vertical: true)
                    .id(request.shownID)
                }
                if let incoming, chat.approvals.isEmpty {
                    IncomingCard(incoming: incoming, agent: agent, busy: chat.busy, answer: onIncoming)
                }
                SuggestionMenu(text: $draft, agent: agent, directory: directory, focused: active && !chat.ended && !recalled,
                               maxHeight: listRoom, link: link, skills: $skills)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
                VStack(spacing: Theme.Space.xs) {
                    KeyWarning(agent: agent, directory: directory)
                    inputBar
                    if !Theme.isTerminal, chat.permission != nil || FolderStatus.shared.git[directory] != nil {
                        HStack {
                            if let mode = chat.permission {
                                PermissionButton(mode: mode, isOpen: choosesPermission) { choosesPermission.toggle() }
                                    .disabled(chat.ended)
                                    // Its icon lies below the edge of the message box; the area to click is larger.
                                    .padding(.horizontal, -10.zoomed)
                                    .padding(.vertical, -5.zoomed)
                            }
                            Spacer(minLength: Theme.Space.md)
                            BranchLabel(folder: directory, actions: switcher)
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { inputHeight = $0 }
            }
            .padding(.horizontal, Theme.isTerminal ? 1 : Theme.Space.lg)
            .padding(.top, Theme.Space.xs)
            .padding(.bottom, Theme.isTerminal ? 1 : 14.zoomed)
            .frame(maxWidth: Theme.isTerminal ? .infinity : 808.zoomed)
        }
        // The tab's own height, also if the content were higher.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .bottom)
        .background(Palette.windowBackground)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .background(ClickWatcher(onClick: focusAfterClick))
        .overlayPreferenceValue(PopoverAnchorKey.self, permissionMenu)
        .onAppear(perform: takeFocus)
        .onChange(of: active, takeFocus)
        .onChange(of: focused, takeFocus)
        .onChange(of: chat.approvals.first?.id, focusAfterCard)
        // Not for a new card: a Return meant for the menu would then allow it.
        .onChange(of: active, closePermissionMenu)
        .onChange(of: chat.ended, closePermissionMenu)
        .task(id: [active ? chat.approvals.first?.shownID : nil, "\(returns)"], cardAppears)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)) { change in
            if let window = change.object as? NSWindow, window.occlusionState.contains(.visible) { cardReturns(in: window) }
        }
        // After a dialog or another app, which may have covered the card.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { change in
            if let window = change.object as? NSWindow { cardReturns(in: window) }
        }
    }

    /// After a zoom or a theme switch, the same passage is in view again, or the end still is.
    private func keepPlace() {
        place.task?.cancel()
        place.task = Task {
            // More than once: the list only estimates the height of messages it
            // has not drawn, and corrects itself over the next layouts.
            for _ in 0..<8 {
                guard let held = place.held else { return }
                if let id = held.id { position.scrollTo(id: id, anchor: held.anchor) } else { position.scrollTo(edge: .bottom) }
                do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
            }
            place.held = nil
        }
    }

    /// Starts the pause before Allow once the card is drawn. A very long card
    /// blocks the app meanwhile, and presses from that time must not count.
    @Sendable private func cardAppears() async {
        chat.cardShown(nil)
        guard active, let card = chat.approvals.first else { return }
        var blocked = true
        while blocked {
            let start = ContinuousClock.now
            do { try await Task.sleep(for: .milliseconds(20)) } catch { return }
            blocked = start.duration(to: .now) > .milliseconds(200)
        }
        chat.cardShown(card)
    }

    private func cardReturns(in window: NSWindow) {
        guard window.canBecomeMain else { return } // Not for tooltips and menus.
        chat.cardShown(nil)
        returns += 1
    }

    private func takeFocus() {
        if active, focused { focusToken += 1 }
    }

    /// A click anywhere in the chat is for typing. The permission menu, the
    /// answer field of a question and selected text keep the keyboard.
    private func focusAfterClick(in area: NSView) {
        guard active, !choosesPermission, let window = area.window else { return }
        if let text = window.firstResponder as? NSTextView,
           text.isEditable ? area.bounds.intersects(area.convert(text.bounds, from: text)) : text.selectedRange().length > 0 { return }
        takeFocus()
    }

    private func permissionMenu(_ anchors: [PopoverKind: Anchor<CGRect>]) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                if choosesPermission, let mode = chat.permission, let anchor = anchors[.permission] {
                    DropdownPanel(anchor: anchor, geo: geo, width: PermissionPicker.width(for: agent).zoomed, onClose: closePermissionMenu) {
                        PermissionPicker(account: agent, directory: directory, current: mode, onSelect: pick, onClose: closePermissionMenu)
                    }
                }
            }
            .motion(Theme.Motion.quick, value: choosesPermission)
        }
    }

    /// New chats of this account start with it too.
    private func pick(_ mode: PermissionMode) {
        chat.setPermission(mode)
        PreferencesStore().recordPermission(mode, for: agent)
    }

    private func closePermissionMenu() {
        guard choosesPermission else { return }
        choosesPermission = false
        takeFocus()
    }

    /// The answer field may have had the cursor and is gone now. Only then, so
    /// the terminal keeps it.
    private func focusAfterCard() {
        Task {
            try? await Task.sleep(for: .milliseconds(50))
            if active, let window = NSApp.keyWindow, window.firstResponder === window { takeFocus() }
        }
    }

    @ViewBuilder
    private func row(_ row: ChatRow) -> some View {
        let item = row.items[0]
        switch item.kind {
        case .user where PeerMessage(item.text) != nil:
            PeerBlock(message: PeerMessage(item.text)!)
        case .user:
            MessageBubble {
                if !item.text.isEmpty {
                    DirectedText(text: item.text, font: Theme.Typeface.text(14, Theme.isTerminal ? .bold : .regular), hugs: true, links: true).textSelection(.enabled)
                }
                if !item.attachments.isEmpty {
                    ForEach(Array(item.attachments.enumerated()), id: \.offset) { _, name in AttachmentChip(label: name) }
                }
            }
                .messageActions(item, copy: copy, fork: onFork)
        case .assistant:
            MarkdownText(text: item.text)
                .messageActions(item, copy: copy, fork: onFork)
        case .tool where item.activity != nil:
            ActivityView(row: row, folder: directory)
        case .tool:
            ToolCard(item: item)
        case .time:
            Text(item.text).font(Theme.Typeface.secondary).foregroundStyle(Palette.textMuted)
        case .notice where Theme.isTerminal && item.failedStart:
            // The block's title says it.
            StartFailureView(agent: agent, reason: item.text.replacingOccurrences(of: "Session ended.", with: "")
                                .trimmingCharacters(in: .whitespacesAndNewlines),
                             notSent: item.notSent, onSignIn: onSignIn, onNewChat: chat.ended ? onNewChat : nil)
        case .notice:
            DirectedText(text: item.text, font: Theme.Typeface.text(12), color: Palette.warning)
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

    private func copy(_ item: ChatItem) {
        guard let text = ChatMarkdown.text(of: item) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private var empty: Bool { draft.isEmpty && attachments.isEmpty }

    private var inputBar: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            AttachmentList(attachments: $attachments)
            if Theme.isTerminal { terminalBar }
            messageLine
                // Figma's height of the box, where the window has room for it.
                .frame(minHeight: height > 480.zoomed && !Theme.isTerminal ? 42.zoomed : 0, alignment: .top)
            if !Theme.isTerminal { footer }
        }
        .padding(Theme.Space.sm)
        .background(Theme.isTerminal ? Palette.sidebarBackground : Palette.composerBackground,
                    in: RoundedRectangle(cornerRadius: Theme.Radius.composer))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.composer)
            .stroke(agent.accent.opacity(dropTargeted ? 0.8 : Theme.isTerminal ? 0 : Theme.Tint.composerBorder), lineWidth: dropTargeted ? 1.5 : 1))
        .overlay(alignment: .top) { if Theme.isTerminal { Hairline(.horizontal) } }
        .overlay { if dropTargeted { DropHint(text: "Drop files to attach them", icon: "paperclip", accent: agent.accent) } }
        .dropsFiles(active && !chat.ended && !agent.provider.speaksACP, targeted: $dropTargeted, onAttach)
    }

    private var messageLine: some View {
        HStack(alignment: .top, spacing: Theme.Space.xs) {
            if Theme.isTerminal { PromptMark() }
            editor
            if Theme.isTerminal { sendButton }
        }
    }

    private var editor: some View {
        PromptEditor(text: $draft, height: $draftHeight, isFocused: .constant(false),
                     scale: Zoom.shared.scale, accent: NSColor(agent.accent), focusToken: focusToken,
                     onSubmit: {}, onCancel: {},
                     chat: .init(label: "Message \(agent.label)", onReturn: pressReturn, onEscape: { _ = answerCard(allow: false) },
                                 completion: { suggestion }, onArrow: onArrow, composing: $composing),
                     files: agent.provider.speaksACP ? nil : .init(add: onAttach, targeted: $dropTargeted, link: link))
            .frame(height: min(draftHeight, maxDraftHeight))
            .disabled(chat.ended)
            .overlay(alignment: .leading) {
                if let suggestion {
                    SuggestionHint(text: suggestion)
                } else if draft.isEmpty && !composing {
                    Text(chat.ended ? "Session ended" : "Message \(agent.label)")
                        .font(Theme.Typeface.body)
                        .foregroundStyle(Palette.textPlaceholder)
                        .lineLimit(1)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .onChange(of: composing, dropWhileComposing)
            .onChange(of: suggestion, dropWhileComposing)
    }

    private var footer: some View {
        HStack(spacing: 6.zoomed) {
            if !agent.provider.speaksACP {
                Button("Attach files", systemImage: "paperclip") { Attachment.choose(in: directory, onAttach, done: takeFocus) }
                    .buttonStyle(BoxButtonStyle())
                    .disabled(chat.ended)
                    .help("Attach files")
            }
            // Fewer where the box is narrow; the tab's tooltip names them all.
            ViewThatFits(in: .horizontal) {
                chips(choices)
                chips(Array(choices.prefix(1)))
                chips([])
                Color.clear.frame(width: 0, height: 0)
            }
            Spacer(minLength: 0)
            HStack(spacing: Theme.Space.xs) {
                VoiceMenu(voice)
                MicSlot {
                    Button("Dictate", systemImage: "mic") {
                        Voice.shared.toggle(voice)
                    }
                    .buttonStyle(BoxButtonStyle())
                    .disabled(chat.ended)
                    .help("Dictate")
                }
                sendButton
            }
        }
        .labelStyle(.iconOnly)
    }

    @ViewBuilder private var sendButton: some View {
        if chat.busy {
            Button("Stop", systemImage: "stop.fill", action: chat.interrupt)
                .buttonStyle(BoxButtonStyle(tint: Palette.textPrimary, fill: Palette.popoverBackground))
                .labelStyle(.iconOnly)
                .help("Stop")
        } else {
            let ready = !chat.ended && !empty
            Button(action: send) {
                if Theme.isTerminal {
                    Text("[ send ↩ ]").font(Theme.Typeface.controlSemibold).accessibilityLabel("Send")
                } else {
                    Label("Send", systemImage: "arrow.up")
                }
            }
                .buttonStyle(BoxButtonStyle(tint: ready && Theme.isFoobar ? Theme.onBrand : ready || Theme.isTerminal ? agent.onAccent : Palette.textMuted,
                                            fill: ready || Theme.isTerminal ? agent.accent : Palette.popoverBackground,
                                            wide: Theme.isTerminal, size: Theme.isTerminal ? 32 : 28,
                                            dims: !Theme.isTerminal, gradient: ready ? Theme.brandFill : nil))
                .disabled(!ready)
                .help("Send (↩)")
        }
    }

    /// Terminal's row above the text: the folder, then what the chat runs with.
    private var terminalBar: some View {
        HStack(spacing: 4.zoomed) {
            Text((directory as NSString).abbreviatingWithTildeInPath)
                .font(Theme.Typeface.secondary.weight(.bold))
                .foregroundStyle(Palette.focus)
                .lineLimit(1)
                .truncationMode(.head)
                .padding(.horizontal, 4.zoomed)
                .frame(height: 24.zoomed)
                .background(Palette.borderStrong)
            TerminalBranch(folder: directory, actions: switcher)
            Spacer(minLength: 0)
            if !agent.provider.speaksACP {
                Button("Attach files", systemImage: "paperclip") { Attachment.choose(in: directory, onAttach, done: takeFocus) }
                    .help("Attach files")
            }
            VoiceMenu(voice)
            MicSlot {
                Button("Dictate", systemImage: "mic") {
                    Voice.shared.toggle(voice)
                }
                .help("Dictate")
            }
            ViewThatFits(in: .horizontal) {
                chips(choices)
                chips(Array(choices.prefix(1)))
                chips([])
                Color.clear.frame(width: 0, height: 0)
            }
            if let mode = chat.permission {
                PermissionButton(mode: mode, isOpen: choosesPermission) { choosesPermission.toggle() }
            }
        }
        .buttonStyle(BoxButtonStyle(size: 24))
        .labelStyle(.iconOnly)
        .disabled(chat.ended)
    }

    /// What this chat runs with. It is set before the first message.
    private func chips(_ choices: [String]) -> some View {
        HStack(spacing: (Theme.isTerminal ? 4 : 6).zoomed) {
            InfoChip(text: agent.label) { BrandGlyph(mark: agent.mark, color: agent.accent, size: 14) }
            ForEach(Array(choices.enumerated()), id: \.offset) { _, text in InfoChip(text: text) { EmptyView() } }
        }
    }

    private func dropWhileComposing() {
        if composing { suggestion = nil }
    }

    private func pressReturn() {
        if !answerCard(allow: true), !answerIncoming(start: true) { send() }
    }

    /// Return allows and Esc denies, but only from the empty message box. A held
    /// key repeats, which does not count.
    private func answerCard(allow: Bool) -> Bool {
        guard active, empty, let request = chat.approvals.first, !request.isQuestion,
              let key = NSApp.currentEvent, key.type == .keyDown, !key.isARepeat, [36, 53].contains(key.keyCode),
              key.modifierFlags.isDisjoint(with: [.command, .option, .control, .shift]) else { return false }
        if allow {
            if request.offersAllow { chat.allow(request, always: false, answers: nil) }
        } else {
            chat.deny(request)
        }
        return true
    }

    /// Return starts and Esc discards a waiting prompt, as for a card.
    private func answerIncoming(start: Bool) -> Bool {
        guard active, focused, empty, incoming != nil, chat.approvals.isEmpty,
              let key = NSApp.currentEvent, key.type == .keyDown, !key.isARepeat, [36, 53].contains(key.keyCode),
              key.modifierFlags.isDisjoint(with: [.command, .option, .control, .shift]) else { return false }
        onIncoming(start)
        return true
    }

    private func send() {
        if Voice.shared.holdSend(draft) { return }
        if Usage.isCommand(draft), attachments.isEmpty, !agent.provider.speaksACP {
            (draft, skills) = ("", [])
            return onUsage()
        }
        if SuggestionCatalog.isMcpCommand(draft), attachments.isEmpty, !agent.provider.speaksACP {
            (draft, skills) = ("", [])
            return onMcp()
        }
        // Not taken while the chat loads or cannot run; keep the text for later.
        if chat.send(Draft(text: draft, attachments: attachments, skills: skills)) {
            draft = ""
            attachments = []
            skills = []
        } else if !empty { NSSound.beep() }
    }
}

/// Floats over the end of the chat while its turn has tasks, and opens their list.
private struct TasksButton: View {
    let count: Int
    let running: Int
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.xs) {
                Image(systemName: SideTab.Kind.tasks.icon).font(Theme.font(12)).accessibilityHidden(true)
                Text("\(count) background task\(count == 1 ? "" : "s")\(running > 0 ? " · \(running) running" : "")")
                    .font(Theme.Typeface.caption)
            }
            .foregroundStyle(Palette.textPrimary)
            .padding(.horizontal, 12.zoomed)
            .frame(height: 28.zoomed)
            .background(Palette.elevated.opacity(hovered ? 1 : 0.75), in: Capsule())
            .overlay(Capsule().strokeBorder(Palette.border))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .padding(.bottom, Theme.Space.xs)
        .onHover { hovered = $0 }
        .help("Show background tasks in the side panel")
    }
}

/// Terminal's "❯" before a message box.
struct PromptMark: View {
    var body: some View {
        Text("❯").font(Font(Theme.Typeface.prompt)).foregroundStyle(Palette.success)
            .accessibilityHidden(true)
    }
}

private extension View {
    /// Copy as Markdown and Fork, under the message on hover and in the context menu.
    func messageActions(_ item: ChatItem, copy: @escaping (ChatItem) -> Void, fork: @escaping (ChatItem) -> Void) -> some View {
        modifier(MessageActions(item: item, copy: { copy(item) }, fork: { fork(item) }))
    }
}

private struct MessageActions: ViewModifier {
    let item: ChatItem
    let copy: () -> Void
    let fork: () -> Void
    @State private var hovering = false
    @State private var copies = 0
    @State private var copied = false
    @State private var forks = 0

    func body(content: Content) -> some View {
        // Bottom right of the user's own message, bottom left of an answer.
        VStack(alignment: item.kind == .user ? .trailing : .leading, spacing: Theme.Space.xxs) {
            content
            // Keeps its room while hidden, so that nothing moves on hover.
            HStack(spacing: Theme.Space.xxs) {
                button(copied ? "checkmark" : "doc.on.doc", "Copy as Markdown", bounce: copies) {
                    copy()
                    copies += 1
                    copied = true
                }
                button("arrow.triangle.branch", "Fork into New Chat", bounce: forks) {
                    forks += 1
                    fork()
                }
            }
            .opacity(hovering ? 1 : 0)
            .offset(y: hovering ? 0 : -4.zoomed)
            .allowsHitTesting(hovering)
        }
        .frame(maxWidth: .infinity, alignment: item.kind == .user ? .trailing : .leading)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .motion(Theme.Motion.quick, value: hovering)
        .task(id: copies) {
            do { try await Task.sleep(for: .seconds(1.2)) } catch { return }
            copied = false
        }
        .contextMenu {
            Button("Copy as Markdown", action: copy)
            Button("Fork into New Chat", action: fork)
        }
    }

    private func button(_ icon: String, _ label: String, bounce: Int, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: bounce)
        }
        .buttonStyle(IconButtonStyle(tint: Palette.textSecondary))
        .pointerStyle(.link)
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Figma's "User Message".
struct MessageBubble<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.xs) {
            if Theme.isTerminal { PromptMark() }
            VStack(alignment: .leading, spacing: Theme.Space.xs) { content }
        }
            .font(Theme.isTerminal ? Theme.Typeface.body.weight(.bold) : Theme.Typeface.body)
            // Lines of 22 points, and the border outside the padding.
            .lineSpacing(5.zoomed)
            .padding(.horizontal, Theme.isTerminal ? 0 : 17.zoomed)
            .padding(.vertical, Theme.isTerminal ? 0 : 13.5.zoomed)
            .background(Theme.isTerminal ? .clear : Palette.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.popover))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.popover).strokeBorder(Theme.isTerminal ? .clear : Palette.border))
            .frame(maxWidth: .infinity, alignment: Theme.isTerminal ? .leading : .trailing)
    }
}

/// Figma's "Icon Button" and "Send button" in the message box.
struct BoxButtonStyle: ButtonStyle {
    var tint = Palette.textSecondary
    var fill = Color.clear
    /// For a label of words instead of an icon.
    var wide = false
    var size: CGFloat = 28
    /// Fades while it does nothing.
    var dims = true
    /// Over `fill`.
    var gradient: LinearGradient?
    @State private var hovering = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.button)
        configuration.label
            .font(Theme.font(14))
            .foregroundStyle(tint)
            .fixedSize()
            .padding(.horizontal, wide ? Theme.Space.xs : 0)
            .frame(width: wide ? nil : size.zoomed, height: size.zoomed)
            .background(gradient.map(AnyShapeStyle.init) ?? AnyShapeStyle(fill == .clear && hovering && enabled ? Palette.hover : fill), in: shape)
            .contentShape(shape)
            .terminalBorder()
            .opacity(configuration.isPressed ? 0.7 : enabled || !dims ? 1 : 0.5)
            .onHover { hovering = $0 }
    }
}

/// Figma's "Chip", without a menu.
private struct InfoChip<Icon: View>: View {
    let text: String
    @ViewBuilder let icon: Icon

    var body: some View {
        HStack(spacing: 6.zoomed) {
            icon
            Text(Theme.isTerminal ? text.lowercased() : text)
                .font(Theme.isTerminal ? Theme.Typeface.secondary : Theme.Typeface.secondary.weight(.medium))
                .foregroundStyle(Palette.textPrimary)
                .accessibilityLabel(text)
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, (Theme.isTerminal ? 4 : 10).zoomed)
        .frame(height: (Theme.isTerminal ? 24 : 28).zoomed)
        .background(Theme.isTerminal ? Palette.elevated : Palette.popoverBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Palette.border))
    }
}

/// Where the transcript is scrolled to, as a passage and not in points. Not
/// observed: it changes with every scroll and no view shows it.
private final class TranscriptPlace {
    static let space = "transcript"
    /// The messages that are drawn, in the transcript's own coordinates.
    var rows: [UUID: CGRect] = [:]
    var scroll: ScrollGeometry?
    /// The message to keep in view, and the point of it that is as far down in
    /// the view as in the message. No message while the end of the chat is in view.
    var held: (id: UUID?, anchor: UnitPoint)?
    var task: Task<Void, Never>?

    /// Before a zoom. Several quick steps keep the first passage.
    func hold() {
        guard held == nil, let scroll else { return }
        let view = scroll.visibleRect
        guard view.maxY < scroll.contentSize.height - 2 else { return held = (nil, .bottom) }
        // The one nearest to the middle, if possible one with such a point.
        let seen = rows.filter { $0.value.maxY > view.minY && $0.value.minY < view.maxY }.map { id, row in
            let room = view.height - row.height
            let part = abs(room) < 1 ? 0.5 : (row.minY - view.minY) / room
            return (id: id, part: part, away: max(row.minY - view.midY, view.midY - row.maxY, 0) + ((0...1).contains(part) ? 0 : view.height))
        }
        if let best = seen.min(by: { $0.away < $1.away }) {
            held = (best.id, UnitPoint(x: 0.5, y: min(max(best.part, 0), 1)))
        }
    }
}

/// Figma's "Line" in the message box: a suggested message and how to take it.
private struct SuggestionHint: View {
    let text: String

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            Text(text.directed).font(Theme.Typeface.body).truncationMode(.tail)
            HStack(spacing: 6.zoomed) {
                Text("tab")
                    .font(Theme.Typeface.key)
                    .foregroundStyle(Palette.textSecondary)
                    .padding(.horizontal, 6.zoomed)
                    .padding(.vertical, 1.zoomed)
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
struct NoticeBox<Action: View>: View {
    let text: String
    @ViewBuilder let action: Action

    var body: some View {
        HStack(spacing: 10.zoomed) {
            Image(systemName: "info.circle").font(Theme.font(14)).frame(width: 16.zoomed, height: 16.zoomed)
            DirectedText(text: text, font: Theme.Typeface.text(12), color: Palette.textSecondary)
                .font(Theme.Typeface.secondary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            action
        }
        .foregroundStyle(Palette.textSecondary)
        .padding(.horizontal, 14.zoomed)
        .padding(.vertical, 10.zoomed)
        .background(Palette.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Palette.border))
    }
}

/// Figma's "Account" button, the main action in a session, and its "Secondary".
struct AccountButtonStyle: ButtonStyle {
    let agent: AgentID
    var secondary = false
    /// The key that does the same.
    var shortcut: String?
    var height: CGFloat = 28
    var font = Theme.Typeface.secondary.weight(.medium)

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.button)
        HStack(spacing: 6.zoomed) {
            if Theme.isTerminal { Text("[").accessibilityHidden(true) }
            configuration.label.font(font)
            if let shortcut {
                Text(shortcut).font(Theme.Typeface.caption).foregroundStyle(Theme.Palette.faded(secondary ? Palette.textPrimary : Theme.isFoobar ? Theme.onBrand : agent.onAccent, 0.75)).accessibilityHidden(true)
            }
            if Theme.isTerminal { Text("]").accessibilityHidden(true) }
        }
        .foregroundStyle(secondary ? Palette.textPrimary : Theme.isFoobar ? Theme.onBrand : agent.onAccent)
        .padding(.horizontal, Theme.Space.sm)
        .frame(height: height.zoomed)
        .background(secondary ? AnyShapeStyle(.clear) : Theme.brandFill.map(AnyShapeStyle.init) ?? AnyShapeStyle(agent.accent), in: shape)
        .overlay { if secondary { shape.strokeBorder(Palette.borderStrong) } }
        .contentShape(shape)
        .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Terminal's block for an agent that did not start. Its actions are the app's own.
struct StartFailureView: View {
    let agent: AgentID
    let reason: String
    let notSent: Bool
    let onSignIn: () -> Void
    /// Where this chat can't take another message.
    var onNewChat: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            HStack(spacing: Theme.Space.xs) {
                Text("✗").foregroundStyle(Palette.error).accessibilityHidden(true)
                Text("Could not start \(agent.label)").foregroundStyle(Palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
            .font(Theme.font(14, .bold))
            if !reason.isEmpty {
                // The title already says that it did not start.
                Text(reason.replacingOccurrences(of: "^Could not start (Claude|Codex): ", with: "", options: .regularExpression)).font(Theme.font(14)).foregroundStyle(Palette.textSecondary).textSelection(.enabled)
            }
            HStack(spacing: Theme.Space.xs) {
                Button("sign in", action: onSignIn)
                    .buttonStyle(AccountButtonStyle(agent: agent, height: 32, font: Theme.font(14, .bold)))
                    .accessibilityLabel("Sign in to \(agent.label)")
                if let onNewChat {
                    Button("new chat", action: onNewChat)
                        .buttonStyle(AccountButtonStyle(agent: agent, secondary: true, height: 32, font: Theme.font(14)))
                        .accessibilityLabel("New Chat")
                }
            }
            .padding(.top, 4.zoomed)
            if notSent {
                Text("Your message is still here and was not sent.")
                    .font(Theme.Typeface.secondary)
                    .foregroundStyle(Palette.textMuted)
            }
        }
        .padding(.leading, Theme.Space.sm)
        .overlay(alignment: .leading) { Rectangle().fill(Palette.error).frame(width: 1) }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CodeBox: View {
    let text: String
    var color = Palette.textPrimary

    var body: some View {
        // ponytail: long output is cut; the full text is in Claude's transcript.
        DirectedText(text: String(text.count > 4000 ? text.prefix(4000) + "\n…" : text[...]), font: Theme.Typeface.code(12), color: color, code: true)
            .font(Theme.Typeface.path)
            .foregroundStyle(color)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Space.xs)
            .background(Palette.sidebarBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
    }
}

private extension ApprovalRequest.Block {
    var color: Color {
        switch kind {
        case .plain, .markdown: Palette.textPrimary
        case .added: Palette.success
        case .removed: Palette.error
        }
    }
}

/// "Working", and in verbose mode the files that the agent works on.
private struct WorkingRow: View {
    let files: [String]
    /// One choice for all chats.
    @AppStorage("verbose") private var verbose = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            HStack(spacing: Theme.Space.xs) {
                spinner
                Text("Working").font(Theme.Typeface.caption).foregroundStyle(Palette.textSecondary)
                Toggle("Verbose", isOn: $verbose)
                    .toggleStyle(.checkbox)
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(Palette.textMuted)
                    .help("Show the files the agent works on")
            }
            if verbose {
                ForEach(files, id: \.self) { file in
                    HStack(spacing: Theme.Space.xs) {
                        Image(nsImage: NSWorkspace.shared.icon(for: UTType(filenameExtension: (file as NSString).pathExtension) ?? .data))
                            .resizable()
                            .frame(width: 16.zoomed, height: 16.zoomed)
                            .accessibilityHidden(true)
                        Text(file.directed)
                            .font(Theme.Typeface.path)
                            .foregroundStyle(Palette.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        spinner
                    }
                }
            }
        }
    }

    private var spinner: some View { ProgressView().controlSize(.small).zoomedControl() }
}

private struct ToolDetail: View {
    let input: [String: Any]

    var body: some View {
        ForEach(Array(ApprovalRequest.blocks(input).enumerated()), id: \.offset) { _, block in
            if block.kind == .markdown { MarkdownText(text: block.text) } else { CodeBox(text: block.text, color: block.color) }
        }
    }
}

/// A tool without a card of its own in `ActivityView`, such as a web search.
struct ToolCard: View {
    let item: ChatItem
    @State private var open = false
    private var failed: Bool { item.state == .failed || item.state == .stopped }
    private var output: String? { item.output ?? (item.state == .stopped ? "Stopped before finishing." : nil) }

    var body: some View {
        DisclosureGroup(isExpanded: $open) {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                ToolDetail(input: item.input)
                if let output, !output.isEmpty {
                    CodeBox(text: output, color: failed ? Palette.error : Palette.textSecondary)
                }
            }
            .padding(.top, Theme.Space.xs)
        } label: {
            HStack(spacing: Theme.Space.xs) {
                Image(systemName: output == nil ? "circle.dotted" : failed ? "xmark.circle" : "checkmark.circle")
                    .foregroundStyle(failed ? Palette.error : output == nil ? Palette.textSecondary : Palette.success)
                if Theme.isTerminal {
                    Text(item.state == .stopped ? "Stopped" : failed ? "Failed" : output == nil ? "Running" : "Done")
                        .font(Theme.Typeface.caption)
                }
                Text(item.toolName).font(Theme.Typeface.controlMedium)
                Text(ApprovalRequest.summary(item.input).directed)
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

/// Figma's "Approval Card". Everything that Allow permits can be read on it.
private struct ApprovalCard: View {
    let chat: any AgentChat
    let request: ApprovalRequest
    let agent: AgentID
    let room: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(spacing: Theme.Space.xs) {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(Theme.font(14))
                    .foregroundStyle(Palette.warning)
                    .frame(width: 16.zoomed, height: 16.zoomed)
                Text(request.title.showingHidden.directed).font(Theme.Typeface.controlMedium).foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: request.title.directedAlignment)
            }
            if !request.reason.isEmpty || !request.blocks.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Space.sm) {
                        if !request.reason.isEmpty { quiet(request.reason, font: Theme.Typeface.secondary) }
                        ForEach(Array(request.blocks.enumerated()), id: \.offset) { _, block in box(block) }
                    }
                }
                .scrollIndicatorsFlash(onAppear: true)
                .frame(maxHeight: min(220.zoomed, room))
                .fixedSize(horizontal: false, vertical: true)
            }
            if !request.folder.isEmpty { quiet(request.folder, font: Theme.Typeface.path) }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.xs) { buttons }
                VStack(alignment: .trailing, spacing: Theme.Space.xs) { buttons }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(14.zoomed)
        .background(Palette.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.send))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.send)
            .strokeBorder(Theme.isTerminal ? Palette.warning : agent.accent))
    }

    @ViewBuilder private var buttons: some View {
        Button("Deny") { chat.deny(request) }
            .buttonStyle(AccountButtonStyle(agent: agent, secondary: true, shortcut: "esc"))
        if !request.suggestions.isEmpty {
            Button("Always Allow") { chat.allow(request, always: true, answers: nil) }
                .buttonStyle(AccountButtonStyle(agent: agent, secondary: true))
        }
        if request.offersAllow {
            Button("Allow") { chat.allow(request, always: false, answers: nil) }
                .buttonStyle(AccountButtonStyle(agent: agent, shortcut: "⏎"))
        }
    }

    private func quiet(_ text: String, font: Font) -> some View {
        DirectedText(text: text.showingHidden, font: Theme.Typeface.text(12), color: Palette.textSecondary)
            .font(font)
            .foregroundStyle(Palette.textSecondary)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func box(_ block: ApprovalRequest.Block) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            if !block.label.isEmpty { quiet(block.label, font: Theme.Typeface.secondary) }
            VStack(alignment: .leading, spacing: 0) {
                if block.kind == .markdown {
                    MarkdownText(text: block.text)
                } else {
                    ForEach(Array(block.text.showingHidden.inParts.enumerated()), id: \.offset) { _, part in
                        DirectedText(text: part, font: Theme.Typeface.code(12), color: block.color, code: true)
                            .font(Theme.Typeface.path)
                            .foregroundStyle(block.color)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.Space.sm)
            .padding(.vertical, Theme.Space.xs)
            .background(Palette.windowBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Palette.border))
        }
    }
}

extension String {
    /// Characters that could hide or reorder a part of a command, as their codes.
    var showingHidden: String {
        var shown = String.UnicodeScalarView()
        for scalar in replacingOccurrences(of: "\r\n", with: "\n").unicodeScalars {
            let category = scalar.properties.generalCategory
            // Joiners belong to emoji and to some scripts.
            let harmless = ["\n", "\t", "\u{200C}", "\u{200D}"].contains(scalar)
            if !harmless, [.control, .format, .lineSeparator, .paragraphSeparator].contains(category) {
                shown.append(contentsOf: "\\u{\(String(scalar.value, radix: 16))}".unicodeScalars)
            } else {
                shown.append(scalar)
            }
        }
        return String(shown)
    }

    /// Pieces of at most 100 lines and 8,000 characters: one very high text is not drawn.
    var inParts: [String] {
        var parts: [String] = [], part = "", lines = 0, count = 0
        for character in self {
            if character == "\n" { lines += 1 }
            if lines == 100 || count == 8000 {
                parts.append(part)
                (part, lines, count) = ("", 0, 0)
                if character == "\n" { continue } // The next piece starts on its own line.
            }
            part.append(character)
            count += 1
        }
        return parts + (part.isEmpty && !parts.isEmpty ? [] : [part])
    }
}

/// The answers on a question card, by the key of their question. Typed text and
/// choices are kept apart, so text that equals a choice stays text.
struct QuestionAnswers {
    private(set) var typed: [String: String] = [:]
    private(set) var chosen: [String: [String]] = [:]

    /// The field also reports text that did not change.
    mutating func type(_ text: String, for key: String) {
        guard text != typed[key] ?? "" else { return }
        typed[key] = text
        chosen[key] = nil
    }

    mutating func choose(_ label: String, for key: String, multiple: Bool) {
        typed[key] = nil
        let old = multiple ? chosen[key] ?? [] : []
        chosen[key] = old.contains(label) ? old.filter { $0 != label } : old + [label]
    }

    /// Nil while there is none.
    subscript(key: String) -> String? {
        let text = typed[key] ?? "", answer = text.isEmpty ? (chosen[key] ?? []).joined(separator: ", ") : text
        return answer.allSatisfy(\.isWhitespace) ? nil : answer
    }
}

/// Reports a plain click inside its bounds, also the one that brings the window
/// to the front, and takes none of it. A drag selects text and is no click.
private struct ClickWatcher: NSViewRepresentable {
    let onClick: (NSView) -> Void

    final class Area: NSView {
        var onClick: (NSView) -> Void = { _ in }
        private var monitor: Any?
        private var pressed: NSPoint?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = window == nil ? nil : NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { [weak self] event in
                self?.watch(event)
                return event
            }
        }

        private func watch(_ event: NSEvent) {
            guard event.window === window else { return }
            let point = event.locationInWindow
            if event.type == .leftMouseDown {
                let plain = event.clickCount == 1 && event.modifierFlags.isDisjoint(with: [.command, .option, .control, .shift])
                pressed = plain && bounds.contains(convert(point, from: nil)) ? point : nil
            } else if let start = pressed {
                pressed = nil
                guard hypot(point.x - start.x, point.y - start.y) < 4 else { return }
                // After the click has done its own work.
                DispatchQueue.main.async { [weak self] in
                    if let self { onClick(self) }
                }
            }
        }
    }

    func makeNSView(context: Context) -> Area { Area() }

    func updateNSView(_ area: Area, context: Context) { area.onClick = onClick }
}

/// Figma's "Question Card".
private struct QuestionCard: View {
    let chat: any AgentChat
    let request: ApprovalRequest
    let agent: AgentID
    let room: CGFloat
    @State private var answers = QuestionAnswers()
    /// The answer field with the cursor, by the key of its question.
    @FocusState private var typing: String?

    private var questions: [[String: Any]] { request.input["questions"] as? [[String: Any]] ?? [] }
    private static func key(_ question: [String: Any]) -> String { question["key"] as? String ?? question["question"] as? String ?? "" }
    private var given: [String: String] {
        Dictionary(questions.compactMap { question in answers[Self.key(question)].map { (Self.key(question), $0) } }) { $1 }
    }
    private var complete: Bool { questions.allSatisfy { answers[Self.key($0)] != nil } }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.md) {
                    ForEach(Array(questions.enumerated()), id: \.offset) { _, question in
                        questionView(question)
                    }
                }
            }
            .scrollIndicatorsFlash(onAppear: true)
            .frame(maxHeight: min(420.zoomed, room))
            .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.xs) { buttons }
                VStack(alignment: .trailing, spacing: Theme.Space.xs) { buttons }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(20.zoomed)
        .background(Palette.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.popover))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.popover).strokeBorder(agent.accent))
    }

    @ViewBuilder private var buttons: some View {
        Button("Skip") { chat.deny(request) }
            .buttonStyle(AccountButtonStyle(agent: agent, secondary: true, height: 32))
        Button("Answer") { chat.allow(request, always: false, answers: given) }
            .buttonStyle(AccountButtonStyle(agent: agent, height: 32))
            .disabled(!complete)
            .opacity(complete ? 1 : 0.5)
    }

    @ViewBuilder
    private func questionView(_ question: [String: Any]) -> some View {
        let title = question["question"] as? String ?? ""
        let key = Self.key(question)
        let multiple = question["multiSelect"] as? Bool ?? false
        let options = question["options"] as? [[String: Any]] ?? []
        let chosen = answers.chosen[key] ?? []

        Text(title.directed)
            .font(Theme.Typeface.heading)
            .foregroundStyle(Palette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(title.directedAlignment == .trailing ? .trailing : .leading)
            .frame(maxWidth: .infinity, alignment: title.directedAlignment)
        if !options.isEmpty {
            VStack(spacing: Theme.Space.xs) {
                ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                    if let label = option["label"] as? String {
                        OptionRow(title: label, description: option["description"] as? String ?? "",
                                  selected: chosen.contains(label), multiple: multiple, accent: agent.accent) {
                            answers.choose(label, for: key, multiple: multiple)
                        }
                    }
                }
            }
        }
        let field = Binding(get: { answers.typed[key] ?? "" }, set: { answers.type($0, for: key) })
        TextField("Your own answer", text: field,
                  prompt: Text("Or type your own answer").foregroundStyle(Palette.textPlaceholder))
            .textFieldStyle(.plain)
            .font(Theme.Typeface.control)
            .foregroundStyle(Palette.textPrimary)
            .focused($typing, equals: key)
            .padding(.horizontal, Theme.Space.sm)
            .padding(.vertical, Theme.Space.xs)
            .background(Palette.sidebarBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Palette.border))
            // The field itself is only as high as its text.
            .contentShape(Rectangle())
            .onTapGesture { typing = key }
    }
}

/// Figma's "Option Row": one answer in a question card.
private struct OptionRow: View {
    let title: String
    let description: String
    let selected: Bool
    let multiple: Bool
    let accent: Color
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control)
        Button(action: action) {
            HStack(alignment: .top, spacing: Theme.Space.sm) {
                Image(systemName: !selected ? "circle" : multiple ? "checkmark.circle.fill" : "largecircle.fill.circle")
                    .font(Theme.font(14))
                    .foregroundStyle(selected ? accent : Palette.borderStrong)
                    .frame(width: 16.zoomed, height: 16.zoomed)
                    .padding(.vertical, 2.zoomed)
                VStack(alignment: title.directedAlignment == .trailing ? .trailing : .leading, spacing: 0) {
                    Text(title.directed).font(Theme.Typeface.controlMedium).foregroundStyle(Palette.textPrimary)
                    if !description.isEmpty {
                        Text(description.directed).font(Theme.Typeface.secondary).foregroundStyle(Palette.textMuted)
                    }
                }
                .multilineTextAlignment(title.directedAlignment == .trailing ? .trailing : .leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: title.directedAlignment)
            }
            .padding(.horizontal, Theme.Space.sm)
            .padding(.vertical, 10.zoomed)
            .background(selected ? Palette.selection : .clear, in: shape)
            .overlay(shape.strokeBorder(selected ? Palette.borderStrong : Palette.border))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
