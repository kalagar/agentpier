import SwiftUI

// Two chats side by side, and what one sends to the other.

/// The tool with which an agent sends a prompt to the chat beside it. It asks
/// nothing: the prompt waits there for the user.
enum SendToOther {
    static let tool = "send_to_other_chat"
    static let description = """
        Send a prompt to the chat that is open beside yours in AgentPier. Use it only when the user asks you to, \
        in any words or language. The prompt waits there until the user starts it. The other agent's reply then \
        arrives here as a message, so end your turn after this call.
        """
    static var schema: [String: Any] {
        ["type": "object", "required": ["message"], "properties": ["message": [
            "type": "string",
            "description": "The prompt. The other agent does not see this conversation, so describe the task completely.",
        ]]]
    }
    static let sent = "The prompt is in the other chat and waits for the user. Its reply will arrive here."
    static let unavailable = "No chat is open beside this one."
}

/// A message from the other chat. The first line says so, which the agent reads
/// and which marks the message also in a reopened conversation.
struct PeerMessage: Equatable {
    enum Kind: String {
        case prompt = "Prompt from ", reply = "Reply from ", failure = "Not delivered to "
    }
    var kind: Kind
    /// The sender's account, and its side.
    var sender: String
    var body: String

    var caption: String { kind.rawValue + sender }
    var text: String { "[\(caption)]\n\n\(body)" }

    init(_ kind: Kind, from sender: String, body: String) {
        (self.kind, self.sender, self.body) = (kind, sender, body)
    }

    init?(_ text: String) {
        guard text.hasPrefix("["), let end = text.range(of: "]\n\n") else { return nil }
        let caption = text[text.index(after: text.startIndex)..<end.lowerBound]
        guard !caption.contains("\n"), caption.hasSuffix(" chat"),
              let kind = [Kind.prompt, .reply, .failure].first(where: { caption.hasPrefix($0.rawValue) }) else { return nil }
        self.init(kind, from: String(caption.dropFirst(kind.rawValue.count)), body: String(text[end.upperBound...]))
    }

    /// The account's colour, or a quiet one for an account that is gone.
    @MainActor var colour: Color {
        AgentID.accountRows.first { sender.hasPrefix($0.label + " · ") }?.accent ?? Theme.Palette.textMuted
    }
}

/// A prompt that waits for the user. Never saved.
struct IncomingPrompt: Equatable {
    /// The chat that asked.
    let from: UUID
    let message: PeerMessage
    var arrived = ContinuousClock.now
}

/// What the split button opens beside a chat.
enum SplitChoice {
    case new(AgentID), open(Session), side(SideTab.Kind)
}

struct SplitMenu: View {
    let store: SessionStore
    let session: Session
    let onSplit: (Session, SplitChoice) -> Void

    var body: some View {
        Menu {
            Section("Open beside this chat") {
                ForEach(AgentID.accountRows.filter(\.isConfigured), id: \.self) { agent in
                    Button("New Chat · \(agent.label)") { onSplit(session, .new(agent)) }
                }
                let others = store.tabs(of: session.project).filter { $0 !== session && !$0.pinned }
                if !others.isEmpty {
                    Menu("Open Chat") {
                        ForEach(others) { other in
                            Button("\(other.title) · \(other.agent.label)") { onSplit(session, .open(other)) }
                        }
                    }
                }
            }
            Button("Terminal") { onSplit(session, .side(.terminal)) }
            Button("Browser") { onSplit(session, .side(.browser)) }
        } label: {
            Image(systemName: "rectangle.split.2x1").foregroundStyle(Theme.Palette.textSecondary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Open beside this chat")
        .accessibilityLabel("Split")
    }
}

/// Above each of two chats: its account, its side, the split button, and for
/// the right one the close button.
struct PaneHeader: View {
    let store: SessionStore
    let session: Session
    let isLeft: Bool
    let onSplit: (Session, SplitChoice) -> Void
    let onClose: (Session) -> Void

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            BrandGlyph(mark: session.agent.mark, color: session.accent, size: 14)
            Text(session.agent.label).font(Theme.Typeface.secondary.weight(.semibold))
                .foregroundStyle(Theme.Palette.textPrimary)
            Text(isLeft ? "Left" : "Right").font(Theme.Typeface.caption).foregroundStyle(Theme.Palette.textMuted)
            Spacer()
            SplitMenu(store: store, session: session, onSplit: onSplit)
            if !isLeft {
                Button("Close Chat", systemImage: "xmark") { onClose(session) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(IconButtonStyle(tint: Theme.Palette.textSecondary))
            }
        }
        .padding(.leading, Theme.Space.md)
        .padding(.trailing, Theme.Space.xs)
        .frame(height: 36.zoomed)
        .overlay(alignment: .bottom) { Hairline(.horizontal) }
    }
}

/// The card of a prompt from the other chat.
struct IncomingCard: View {
    let incoming: IncomingPrompt
    let agent: AgentID
    /// The chat is working, so the prompt cannot start yet.
    let busy: Bool
    /// Return and Esc answer it, which only the message box of a chat does.
    var keys = true
    let answer: (_ start: Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(incoming.message.caption).font(Theme.Typeface.secondary.weight(.semibold))
                .foregroundStyle(incoming.message.colour)
            ScrollView {
                Text(incoming.message.body.showingHidden)
                    .font(Theme.Typeface.path)
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: 160.zoomed)
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Theme.Space.xs) {
                Spacer()
                Button("Discard") { answer(false) }
                    .buttonStyle(AccountButtonStyle(agent: agent, secondary: true, shortcut: keys ? "esc" : nil))
                Button("Start") { answer(true) }
                    .buttonStyle(AccountButtonStyle(agent: agent, shortcut: keys ? "⏎" : nil))
                    .disabled(busy)
            }
        }
        .padding(14.zoomed)
        .background(Theme.Palette.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.send))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.send).strokeBorder(agent.accent))
    }
}

/// A prompt or reply in the transcript, marked with its sender.
struct PeerBlock: View {
    let message: PeerMessage

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            Text(message.caption).font(Theme.Typeface.caption.weight(.semibold))
                .foregroundStyle(Theme.Palette.textSecondary)
            MarkdownText(text: message.body)
        }
        .padding(.leading, Theme.Space.sm)
        .overlay(alignment: .leading) { Rectangle().fill(message.colour).frame(width: 2) }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PaneFocusedKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// False for the chat beside the one that has the keyboard.
    var paneFocused: Bool {
        get { self[PaneFocusedKey.self] }
        set { self[PaneFocusedKey.self] = newValue }
    }
}

extension WorkspaceController {
    func split(_ session: Session, _ choice: SplitChoice) {
        switch choice {
        case .new(let agent): store.pair(session, newChat(agent, beside: session))
        case .open(let other): store.pair(session, other)
        case .side(let kind):
            store.select(session)
            newSideTab(kind)
        }
    }

    /// Returns why the prompt did not reach the other chat, or nil.
    func send(_ prompt: String, from sender: Session) -> String? {
        guard let other = store.partner(of: sender) else { return SendToOther.unavailable }
        guard other.incoming == nil else { return "The other chat already has a prompt that waits." }
        other.incoming = IncomingPrompt(from: sender.id, message: PeerMessage(.prompt, from: peerName(sender), body: prompt))
        return nil
    }

    private func peerName(_ session: Session) -> String {
        "\(session.agent.label) · \(store.isRight(session) ? "right" : "left") chat"
    }

    /// The user's Start or Discard.
    func answerIncoming(_ session: Session, start: Bool) {
        // Not a Return that was meant for something else.
        guard let incoming = session.incoming, incoming.arrived.duration(to: .now) >= .seconds(1) else { return }
        let name = peerName(session)
        guard start else {
            session.incoming = nil
            return tell(incoming.from, .failure, name, "The user discarded the prompt.", from: session)
        }
        guard !session.busy else { return }
        let finished = session.chat.turn.finished
        guard session.chat.send(Draft(text: incoming.message.text)) else {
            session.setup?.errorMessage = session.chat.items.last?.text
            return
        }
        session.incoming = nil
        Task { await returnReply(of: session, to: incoming.from, after: finished, name: name) }
    }

    private func returnReply(of session: Session, to asker: UUID, after finished: Int, name: String) async {
        var worked = false
        while true {
            try? await Task.sleep(for: .milliseconds(200))
            guard store.sessions.contains(where: { $0 === session }) else {
                return tell(asker, .failure, name, "That chat was closed.", from: nil)
            }
            let turn = session.chat.turn
            worked = worked || turn.busy
            if !turn.busy, turn.finished > finished { break }
            if !turn.busy, session.chat.ended || worked && turn.stopped || session.chat.items.last?.failedStart == true {
                return tell(asker, .failure, name, "The turn was stopped or failed.", from: session)
            }
        }
        let items = session.chat.items
        let start = items.lastIndex { $0.kind == .user }.map { $0 + 1 } ?? 0
        let reply = items[start...].filter { $0.kind == .assistant }.map(\.text).joined(separator: "\n\n")
        tell(asker, .reply, name, reply.isEmpty ? "The turn ended without a written reply." : reply, from: session)
    }

    /// Sends to the chat that asked, once it is free. `from` shows why if it cannot.
    func tell(_ asker: UUID, _ kind: PeerMessage.Kind, _ name: String, _ body: String, from session: Session?) {
        Task {
            while let chat = store.sessions.first(where: { $0.id == asker }) {
                if !chat.busy, chat.chat.approvals.isEmpty {
                    if !chat.chat.send(Draft(text: PeerMessage(kind, from: name, body: body).text)) {
                        session?.chat.explain("Couldn't send to \(chat.agent.label): that chat cannot take messages.")
                    }
                    return
                }
                try? await Task.sleep(for: .milliseconds(200))
            }
            session?.chat.explain("Couldn't send to the other chat: that chat was closed.")
        }
    }
}
