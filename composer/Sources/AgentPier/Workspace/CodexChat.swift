import Foundation
import Observation

/// The conversation is gone, or the agent cannot resume it.
struct ResumeFailure {
    /// In the agent's words.
    var reason: String
    /// The messages that did not reach the conversation.
    var unsent: String
    var attachments: [Attachment] = []
    var skills: [Skill] = []
    /// The conversation took an earlier message from the same chat.
    var acceptedBefore = false
    /// The agent's program did not run at all, so the next message can start it.
    var notStarted = false

    /// The line that says so, if there is one. Other errors do not count,
    /// because the conversation still exists after them.
    static func reason(in text: String) -> String? {
        text.split(whereSeparator: \.isNewline).map(String.init).first { line in
            line.contains("No conversation found with session ID")
        }
    }
}

/// What `ChatView` needs from a chat backend (Claude or Codex).
@MainActor
protocol AgentChat: AnyObject {
    var items: [ChatItem] { get }
    /// The finished edits since the chat was opened, also those of subagents.
    var edits: [AgentEdit] { get }
    var approvals: [ApprovalRequest] { get }
    var turn: TurnState { get }
    var ended: Bool { get }
    /// The agent's own id for this conversation, once it has one.
    var sessionID: String? { get }
    /// The agent began to answer, so it has saved the message and the
    /// conversation can be reopened by its id.
    var answered: Bool { get }
    /// Called once, after the chat has ended because of it.
    var onResumeFailed: ((ResumeFailure) -> Void)? { get set }
    /// Called with messages that did not reach the conversation, which goes on.
    /// The flag is false when it took none of this chat's messages so far.
    var onReturned: ((_ drafts: [Draft], _ accepted: Bool) -> Void)? { get set }
    /// Called with a suggested next message, and with nil when it is outdated.
    var onSuggestion: ((String?) -> Void)? { get set }
    /// Opens a new chat with a first message, after the user allowed it.
    /// Returns why it did not start, or nil.
    var onOpenChat: ((String) async -> String?)? { get set }
    /// Puts a prompt into the chat beside this one. Returns why it did not, or nil.
    var onSendToOther: ((String) -> String?)? { get set }
    /// Looks at a page in the chat's own browser tab.
    var onBrowser: ((AgentBrowser.Action) async -> AgentBrowser.Answer)? { get set }
    /// The element of that tab with a number, for the card.
    var browserElement: ((Int) -> String?)? { get set }
    /// Messages in `items` that the conversation does not have yet.
    var undelivered: [Draft] { get }
    /// False when the message was not accepted, so the caller keeps the draft.
    func send(_ draft: Draft) -> Bool
    func interrupt()
    func stop()
    func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?)
    func deny(_ request: ApprovalRequest)
    /// What the agent may do without asking. Nil if it has no such modes.
    var permission: PermissionMode? { get }
    /// How much of its context window the conversation fills, 0 to 100. Nil
    /// until the agent reports it.
    var contextUsed: Int? { get }
    /// For Claude, `permission` changes when it has confirmed it. For Codex it counts from the next message.
    func setPermission(_ mode: PermissionMode)
}

extension AgentChat {
    var busy: Bool { turn.busy }
    var edits: [AgentEdit] { [] }
    var permission: PermissionMode? { nil }
    var contextUsed: Int? { nil }
    func setPermission(_ mode: PermissionMode) {}
    // Codex makes no suggestions.
    var onSuggestion: ((String?) -> Void)? { get { nil } set {} }
    // Copilot and Gemini get no tool for new chats.
    var onOpenChat: ((String) async -> String?)? { get { nil } set {} }
    // Gemini cannot send to the other chat.
    var onSendToOther: ((String) -> String?)? { get { nil } set {} }
    // Gemini has no browser tools.
    var onBrowser: ((AgentBrowser.Action) async -> AgentBrowser.Answer)? { get { nil } set {} }
    var browserElement: ((Int) -> String?)? { get { nil } set {} }
}

/// Drives one `codex app-server` process, started by the first message. After
/// Stop or a crash, the next message starts another one, which resumes the
/// conversation. What runs without a question depends on `permission`.
@MainActor
@Observable
final class CodexChat: AgentChat, McpLine {
    /// What Codex gets for a question that was skipped.
    nonisolated static let noAnswer = "No answer"
    /// Changed only by the self-check.
    static var replyTimeout: Duration = .seconds(20)

    private(set) var items: [ChatItem] = []
    private(set) var edits: [AgentEdit] = []
    @ObservationIgnored private var editLog = EditLog()
    var approvals: [ApprovalRequest] { asks.map(\.card) }
    private(set) var turn = TurnState()
    private(set) var ended = false
    private(set) var answered = false
    private(set) var contextUsed: Int?
    @ObservationIgnored var onResumeFailed: ((ResumeFailure) -> Void)?
    @ObservationIgnored var onReturned: ((_ drafts: [Draft], _ accepted: Bool) -> Void)?
    @ObservationIgnored var onOpenChat: ((String) async -> String?)?
    @ObservationIgnored var onSendToOther: ((String) -> String?)?
    @ObservationIgnored var onBrowser: ((AgentBrowser.Action) async -> AgentBrowser.Answer)?
    @ObservationIgnored var browserElement: ((Int) -> String?)?

    @ObservationIgnored private let agent: AgentID
    @ObservationIgnored private let directory: String
    @ObservationIgnored private let model: String?
    @ObservationIgnored private let effort: String?
    @ObservationIgnored private let tab: UUID
    /// For the next message. The connection has the level that counts now.
    private(set) var permission: PermissionMode?
    private var threadID: String?
    @ObservationIgnored private let fork: ForkPoint?
    var sessionID: String? { threadID }

    /// A message that Codex has not confirmed as part of the conversation.
    private struct Message {
        /// `taken`: part of the conversation, but not answered. Only a message with
        /// attachments stays until then, because Codex may still refuse an image.
        enum State { case waiting, sent, accepted, taken }
        /// Of its `ChatItem`; Codex repeats it when it saves the message.
        let id: UUID
        let draft: Draft
        /// Skip's "No answer": not typed, so it never returns to the message box.
        var skip = false
        var state = State.waiting
    }
    private var outbox: [Message] = []
    var undelivered: [Draft] { outbox.filter { !$0.skip }.map(\.draft) }

    /// An open card.
    private struct Ask {
        /// Codex's own number (or text) for its request. Nil for a question
        /// inside an answer, which takes a message as its reply.
        let number: Any?
        var request: CodexRequest
        var card: ApprovalRequest
    }
    /// The oldest one shows.
    private var asks: [Ask] = []
    /// Answers whose question already had a card. Codex sends them twice.
    @ObservationIgnored private var askedItems = Set<String>()

    @ObservationIgnored private var connection: Connection?
    /// The running turn, and the last one that ended.
    @ObservationIgnored private var currentTurn: String?
    @ObservationIgnored private var lastTurn: String?
    @ObservationIgnored private var lastTurnCompleted = false
    /// The turn that already shows why it failed.
    @ObservationIgnored private var explainedTurn: String?
    /// The conversation took a message from this chat.
    @ObservationIgnored private var accepted = false
    /// Codex has the conversation on disk, so if it is missing, it is gone.
    @ObservationIgnored private var saved: Bool

    init(agent: AgentID, directory: String, model: String?, effort: String?, permission: PermissionMode = .account,
         prompt: Draft, tab: UUID, resuming id: String? = nil, forking fork: ForkPoint? = nil) {
        self.permission = permission
        threadID = id
        self.fork = fork
        saved = id != nil
        self.agent = agent
        self.directory = directory
        self.model = model
        self.effort = effort
        self.tab = tab
        send(prompt)
    }

    @discardableResult
    func send(_ draft: Draft) -> Bool {
        guard !draft.isEmpty, !ended else { return false }
        for ask in asks where ask.card.isQuestion {
            close { $0.card.id == ask.card.id }
            if let number = ask.number { respond(number, ask.request.deny) }
        }
        var draft = draft
        draft.text = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
        return deliver(draft)
    }

    private func deliver(_ draft: Draft, skip: Bool = false, isAnswer: Bool = false) -> Bool {
        let item = ChatItem(kind: .user, text: draft.text, isAnswer: isAnswer, attachments: draft.attachments.map(\.name))
        items.append(item)
        outbox.append(Message(id: item.id, draft: draft, skip: skip))
        updateBusy()
        if connection == nil { connect() } else { sendNext() }
        return true
    }

    /// Codex leaves the running command alone when a turn is interrupted, but
    /// ends it with its own process. So Stop does both.
    func interrupt() {
        guard busy else { return }
        turn.stopped = true
        close()
        giveBack { $0.state == .waiting }
        guard let connection, !connection.closing else { return updateBusy() }
        guard !connection.stopping else { return }
        connection.stopping = true
        // Nothing to interrupt: at most subagents work, and they end with Codex.
        guard connection.ready, currentTurn != nil || outbox.contains(where: { $0.state == .sent }) else { return finishStop(connection) }
        interruptTurn(on: connection)
        after(.milliseconds(1500)) { [weak self] in
            if !connection.closing { self?.finishStop(connection) }
        }
    }

    func setPermission(_ mode: PermissionMode) {
        if !ended { permission = mode }
    }

    func stop() {
        ended = true
        asks = []
        guard let connection else { return }
        connection.close()
        // Now, because the app may be about to quit. This ends commands too.
        if connection.process.isRunning { connection.process.terminate() }
    }

    func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {
        // Not what a changed card showed before.
        guard let ask = asks.first(where: { $0.card.shownID == request.shownID }) else { return }
        if ask.card.toolName == OpenChat.card { return openChat(ask) }
        if let action = ask.request.browserAction {
            close { $0.card.id == request.id }
            if let number = ask.number { useBrowser(action, number) }
            return
        }
        guard ask.card.isQuestion else {
            close { $0.card.id == request.id }
            if let number = ask.number {
                respond(number, always && !ask.card.suggestions.isEmpty ? ["decision": "acceptForSession"] : ask.request.allow)
            }
            return
        }
        let given = ask.request.questions.compactMap { question in answers?[question.key].map { (question, $0) } }
        reply(to: ask, given.count == 1 ? given[0].1 : given.map { "\($0.0.title): \($0.1)" }.joined(separator: "\n"),
              result: ["answers": Dictionary(uniqueKeysWithValues: given.map { ($0.0.key, ["answers": [$0.1]]) })])
    }

    func deny(_ request: ApprovalRequest) {
        guard let ask = asks.first(where: { $0.card.id == request.id }) else { return }
        if ask.card.isQuestion { return reply(to: ask, Self.noAnswer, skip: true, result: ask.request.deny) }
        close { $0.card.id == request.id }
        if let number = ask.number { respond(number, ask.request.deny) }
    }

    private func openChat(_ ask: Ask) {
        close { $0.card.id == ask.card.id }
        guard let number = ask.number, let message = ask.card.input["message"] as? String else { return }
        let open = onOpenChat
        Task {
            let problem = if let open { await open(message) } else { OpenChat.unavailable as String? }
            respond(number, CodexRequest.toolResult(problem ?? OpenChat.opened, success: problem == nil))
        }
    }

    private func useBrowser(_ action: AgentBrowser.Action, _ number: Any) {
        let use = onBrowser, asking = connection
        Task {
            let found = if let use { await use(action) } else { AgentBrowser.unavailable }
            // Another process may number its requests the same.
            if connection === asking { respond(number, found.codexResult) }
        }
    }

    /// The answer shows as a message, and is one if the question was inside an answer.
    private func reply(to ask: Ask, _ text: String, skip: Bool = false, result: [String: Any]?) {
        close { $0.card.id == ask.card.id }
        if let number = ask.number {
            items.append(ChatItem(kind: .user, text: text, isAnswer: true))
            respond(number, result)
        } else {
            _ = deliver(Draft(text: text), skip: skip, isAnswer: true)
        }
    }

    /// Without a result, the request is refused as unsupported.
    private func respond(_ number: Any, _ result: [String: Any]?) {
        guard let connection, !connection.closing else { return }
        if let result {
            connection.write(["id": number, "result": result])
        } else {
            connection.write(["id": number, "error": ["code": -32601, "message": "AgentPier does not support this request."]])
        }
    }

    /// Takes cards away. A question stays in the chat as text.
    private func close(_ which: (Ask) -> Bool = { _ in true }) {
        let closed = asks.filter(which)
        guard !closed.isEmpty else { return }
        asks.removeAll(where: which)
        for ask in closed where ask.card.isQuestion {
            items.append(ChatItem(kind: .assistant, text: ask.request.questionText))
        }
    }

    // MARK: MCP servers

    var mcpReady: Bool { connection.map { $0.ready && !$0.closing && !$0.stopping } ?? false }
    var mcpThread: String? { threadID }

    func mcp(_ method: String, _ params: [String: Any]) async throws -> [String: Any] {
        try await withCheckedThrowingContinuation { answer in
            guard let connection, mcpReady else { return answer.resume(throwing: ProcessError.failed("Codex stopped before it answered.")) }
            connection.lastRequest += 1
            let id = connection.lastRequest
            connection.calls[id] = answer
            connection.write(["id": id, "method": method, "params": params])
            after(McpList.timeout) { connection.calls.removeValue(forKey: id)?.resume(throwing: ProcessError.timedOut("Codex")) }
        }
    }

    // MARK: State

    private func updateBusy() {
        let working = currentTurn != nil || subagentsWork || outbox.contains { $0.state == .waiting || $0.state == .sent }
        if turn.busy != working { turn.busy = working }
    }

    private var subagentsWork: Bool { connection.map { !$0.closing && !$0.subagentTurns.isEmpty } ?? false }

    private func notice(_ text: String) { items.append(ChatItem(kind: .notice, text: text)) }

    private func after(_ time: Duration, _ body: @escaping @MainActor () -> Void) {
        Task {
            try? await Task.sleep(for: time)
            body()
        }
    }

    /// A skipped question's "No answer" stays in the chat instead.
    private func take(_ which: (Message) -> Bool) -> [Draft] {
        let taken = outbox.filter { which($0) && !$0.skip }
        outbox.removeAll(where: which)
        guard !taken.isEmpty else { return [] }
        items.removeAll { item in taken.contains { $0.id == item.id } }
        return taken.map(\.draft)
    }

    /// Moves messages from the chat back to the input.
    private func giveBack(_ which: (Message) -> Bool = { _ in true }) {
        let drafts = take(which)
        // A message that still waits may be accepted.
        if !drafts.isEmpty { onReturned?(drafts, accepted || !outbox.isEmpty) }
    }

    /// The turn ended early, by Stop or because Codex is gone.
    private func endTurn() {
        currentTurn = nil
        items.stopTools()
    }

    private func finishStop(_ connection: Connection) {
        connection.close()
        close()
        endTurn()
        // Messages sent after Stop wait for the next process.
        outbox.removeAll { $0.state == .taken }
        giveBack { $0.state != .waiting }
        turn.busy = false
        updateBusy()
    }

    /// Ends the connection, but not the tab.
    private func fail(_ reason: String) {
        connection?.close()
        close()
        endTurn()
        giveBack()
        notice(reason)
        items[items.count - 1].failedStart = !answered && !accepted
        turn.stopped = true
        updateBusy()
    }

    // MARK: Process

    private enum Request { case initialize, account, start, resume, turn(UUID, before: PermissionMode?), interrupt }

    @MainActor
    private final class Connection {
        let process = Process()
        let input = Pipe()
        var buffer = Data()
        var errorTail = ""
        /// Output and errors; the reason for an end is in the errors.
        var openPipes = 2
        var requests: [Int: Request] = [:]
        /// Requests about MCP servers, which a slow reply must not end the chat for.
        var calls: [Int: CheckedContinuation<[String: Any], Error>] = [:]
        var lastRequest = 0
        /// The conversation is open and takes messages.
        var ready = false
        /// The level asked for when the conversation was opened, then the one that counts.
        var permission: PermissionMode?
        /// The account's folders and network for the workspace sandbox, if Codex named them.
        var workspace: [String: Any]?
        /// The latest version of each file change that has not ended.
        var fileChanges: [String: [[String: Any]]] = [:]
        /// Codex has announced the current turn; before that it cannot be interrupted.
        var turnStarted = false
        /// The running turns of subagents, by thread. They can outlive the main turn.
        var subagentTurns: [String: String] = [:]
        /// Subagents that ran when the level changed. They may still have the earlier one.
        var olderSubagents: Set<String> = []
        var stopping = false
        private(set) var closing = false

        /// What Codex or the shell said at the end. Codex also logs here, about
        /// things that did not end it; those lines start with a time.
        var reason: String? {
            let text = errorTail.replacing(#/\x1b\[[0-9;]*m/#, with: "")
            let lines = text.split(whereSeparator: \.isNewline).filter { $0.prefixMatch(of: #/\d{4}-\d\d-\d\dT/#) == nil }
            let reason = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            return reason.isEmpty ? nil : String(reason.suffix(1500))
        }

        func write(_ object: [String: Any]) {
            guard var data = try? JSONSerialization.data(withJSONObject: object) else { return }
            data.append(0x0A)
            try? input.fileHandleForWriting.write(contentsOf: data)
        }

        /// Codex ends by itself when its input closes, with its commands.
        func close() {
            guard !closing else { return }
            closing = true
            calls.values.forEach { $0.resume(throwing: ProcessError.failed("Codex stopped before it answered.")) }
            calls = [:]
            try? input.fileHandleForWriting.close()
            Task {
                try? await Task.sleep(for: .seconds(2))
                if process.isRunning { process.terminate() }
                try? await Task.sleep(for: .seconds(2))
                if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            }
        }
    }

    private func connect() {
        let connection = Connection(), process = connection.process
        self.connection = connection
        let binary = ExecutableLocator.find("codex") ?? "codex"
        let words = agent.executablePrefix.dropLast() + [SessionLauncher.quote(binary), "app-server"]
        // A login shell, so commands and tools see the same PATH as in a terminal.
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", "exec " + words.joined(separator: " ")]
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        let output = Pipe(), errors = Pipe()
        process.standardInput = connection.input
        process.standardOutput = output
        process.standardError = errors
        let descriptor = connection.input.fileHandleForWriting.fileDescriptor
        // Writing to a process that already exited must not kill the app.
        _ = fcntl(descriptor, F_SETNOSIGPIPE, 1)
        // A terminal tab must not inherit it, or closing it would not end Codex.
        _ = fcntl(descriptor, F_SETFD, FD_CLOEXEC)

        // The main queue is FIFO, so chunks and the final EOF stay in order.
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.receive(data, from: connection) } }
        }
        errors.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil }
            let text = String(decoding: data, as: UTF8.self)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    if data.isEmpty { self?.pipeClosed(connection); return }
                    connection.errorTail = String((connection.errorTail + text).suffix(8000))
                }
            }
        }
        do {
            try AgentRecords.run(process, tab: tab)
            request(.initialize, "initialize", ["clientInfo": ["name": "agentpier", "title": "AgentPier", "version": "1.0"],
                                                 "capabilities": ["experimentalApi": true]]) // For `dynamicTools`.
        } catch {
            output.fileHandleForReading.readabilityHandler = nil
            errors.fileHandleForReading.readabilityHandler = nil
            // Later, because `init` calls this before anyone can take the message back.
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, connection === self.connection else { return }
                    self.connection = nil
                    self.fail("Could not start Codex: \(error.localizedDescription)")
                }
            }
        }
    }

    private func receive(_ data: Data, from connection: Connection) {
        if data.isEmpty {
            pipeClosed(connection)
            // A child process can keep the errors open after the agent ended.
            after(.seconds(2)) { [weak self] in self?.disconnected(connection) }
            return
        }
        connection.buffer.append(data)
        while let newline = connection.buffer.firstIndex(of: 0x0A) {
            let line = connection.buffer[connection.buffer.startIndex..<newline]
            let message = try? JSONSerialization.jsonObject(with: line) as? [String: Any]
            connection.buffer.removeSubrange(connection.buffer.startIndex...newline)
            // After Stop, the old answer must not go on.
            if let message, !connection.closing { handle(message, from: connection) }
        }
    }

    private func pipeClosed(_ connection: Connection) {
        connection.openPipes -= 1
        if connection.openPipes == 0 { disconnected(connection) }
    }

    /// The process is gone.
    private func disconnected(_ connection: Connection) {
        guard connection === self.connection else { return }
        let expected = connection.closing
        connection.close()
        self.connection = nil
        if ended { return }
        items.stopTools() // Also a command that went on after its turn.
        let asking = !asks.isEmpty
        close()
        if connection.stopping, !expected {
            finishStop(connection)
        } else if !expected, busy || asking {
            fail(connection.reason ?? (busy ? "Codex stopped before finishing." : "Codex stopped while it waited for your answer."))
        }
        if !outbox.isEmpty { connect() } // Sent while the old process ended.
    }

    // MARK: Requests

    private func request(_ kind: Request, _ method: String, _ params: [String: Any]) {
        guard let connection else { return }
        connection.lastRequest += 1
        let id = connection.lastRequest
        connection.requests[id] = kind
        connection.write(["id": id, "method": method, "params": params])
        expectReply(to: id, on: connection)
    }

    private func expectReply(to id: Int, on connection: Connection) {
        after(Self.replyTimeout) { [weak self] in
            guard let self, connection.requests[id] != nil, !connection.closing else { return }
            // A slow reply must not end a turn that runs, so look again later.
            if self.currentTurn != nil || self.subagentsWork { return self.expectReply(to: id, on: connection) }
            self.fail("Codex did not answer.")
        }
    }

    /// Without the folder: naming it makes Codex mark the project as trusted in
    /// `config.toml`. The process already runs there.
    private func startThread() {
        connection?.permission = permission
        // A copy keeps the tools of its source.
        if let fork {
            let copy: [String: Any] = ["threadId": fork.source, "lastTurnId": fork.at, "excludeTurns": true]
            return request(.start, "thread/fork", (permission?.codexStart ?? [:]).merging(copy) { $1 })
        }
        // The conversation keeps its tools, so a resume does not name them.
        let tools: [[String: Any]] = [["type": "function", "name": OpenChat.tool,
                                       "description": OpenChat.description, "inputSchema": OpenChat.schema]]
            + (onBrowser == nil ? [] : AgentBrowser.dynamicTools)
            + [["type": "function", "name": SendToOther.tool, "description": SendToOther.description, "inputSchema": SendToOther.schema]]
        request(.start, "thread/start", (permission?.codexStart ?? [:]).merging(["dynamicTools": tools]) { $1 })
    }

    private func openThread() {
        guard threadID != nil else { return startThread() }
        connection?.permission = permission
        // Without a level, Codex would go on with the last one, even Full access. So
        // a conversation that is not saved tells the account's setting first.
        guard let level = permission?.codexStart else { return request(.account, "thread/start", ["ephemeral": true]) }
        resumeThread(level)
    }

    private func resumeThread(_ level: [String: Any]) {
        guard let threadID else { return }
        let conversation: [String: Any] = ["threadId": threadID, "cwd": directory, "excludeTurns": true]
        request(.resume, "thread/resume", level.merging(conversation) { $1 })
    }

    /// One at a time, so that messages keep their order. Codex adds a message to
    /// the running turn, or starts one.
    private func sendNext() {
        guard let connection, connection.ready, !connection.stopping, !connection.closing, let threadID,
              !outbox.contains(where: { $0.state == .sent }),
              let index = outbox.firstIndex(where: { $0.state == .waiting }) else { return }
        let level = permission == connection.permission ? nil : permission?.codexTurn(workspace: connection.workspace)
        // A message that joins a turn runs with the level of that turn.
        if level != nil, currentTurn != nil { return }
        let message = outbox[index], text = message.draft.message
        // Codex would go on without a missing image.
        if let problem = message.draft.problem ?? SuggestionCatalog.hold(message.draft, agent: agent, directory: directory) {
            giveBack { $0.id == message.id }
            notice(problem)
            if currentTurn == nil, outbox.isEmpty { turn.stopped = true }
            updateBusy()
            return sendNext()
        }
        outbox[index].state = .sent
        let input: [[String: Any]] = (text.isEmpty ? [] : [["type": "text", "text": text]])
            + message.draft.namedSkills.map { ["type": "skill", "name": $0.name, "path": $0.path] }
            + message.draft.images.map { ["type": "localImage", "path": $0.path] }
        var params: [String: Any] = ["threadId": threadID, "clientUserMessageId": message.id.uuidString, "input": input]
        params["model"] = model
        params["effort"] = effort
        let before = connection.permission
        if let level {
            params.merge(level) { $1 }
            connection.permission = permission
            connection.olderSubagents.formUnion(connection.subagentTurns.keys)
        }
        request(.turn(message.id, before: before), "turn/start", params)
    }

    private func interruptTurn(on connection: Connection) {
        guard connection.turnStarted, let threadID, let currentTurn else { return }
        // An error only means that the turn is over.
        request(.interrupt, "turn/interrupt", ["threadId": threadID, "turnId": currentTurn])
    }

    // MARK: Messages from Codex

    private func handle(_ message: [String: Any], from connection: Connection) {
        if let method = message["method"] as? String {
            let params = message["params"] as? [String: Any] ?? [:]
            if let number = message["id"] {
                asked(method, number, params, connection)
            } else {
                followRequests(method, params, connection)
                followSubagents(method, params, connection)
                if method == "skills/changed" { SuggestionCatalog.changed(agent) }
                if method == "item/completed", let item = params["item"] as? [String: Any] {
                    editLog.add(codex: item) // From any thread.
                    if editLog.edits.count != edits.count { edits = editLog.edits }
                }
                // Subagents have their own threads, which the chat hides.
                if let threadID, params["threadId"] as? String == threadID { notified(method, params, connection) }
            }
        } else if let id = message["id"] as? Int, let answer = connection.calls.removeValue(forKey: id) {
            if let error = message["error"] as? [String: Any] {
                answer.resume(throwing: ProcessError.failed(error["message"] as? String ?? "Codex refused the request."))
            } else {
                answer.resume(returning: message["result"] as? [String: Any] ?? [:])
            }
        } else if let id = message["id"] as? Int, let request = connection.requests.removeValue(forKey: id) {
            let error = (message["error"] as? [String: Any]).map { $0["message"] as? String ?? "Codex refused the request." }
            replied(to: request, message["result"] as? [String: Any] ?? [:], error: error, connection)
        }
    }

    private func asked(_ method: String, _ number: Any, _ params: [String: Any], _ connection: Connection) {
        let request = CodexRequest(method, params, changes: connection.fileChanges[CodexRequest.itemKey(params)])
        // After Stop, nothing more may run.
        if connection.stopping { return respond(number, request.deny) }
        // No card: the prompt waits in the other chat for the user.
        if method == "item/tool/call", params["tool"] as? String == SendToOther.tool {
            let message = OpenChat.message(params["arguments"])
            let problem = message.map { onSendToOther?($0) ?? (onSendToOther == nil ? SendToOther.unavailable : nil) }
                ?? "A message is needed."
            return respond(number, CodexRequest.toolResult(problem ?? SendToOther.sent, success: problem == nil))
        }
        var card = request.card
        if let action = request.browserAction {
            // The level of the running turn, not one picked for the next message.
            let older = connection.olderSubagents.contains(params["threadId"] as? String ?? "")
            if onBrowser == nil || connection.permission == .fullAccess && !older { return useBrowser(action, number) }
            card = AgentBrowser.card(UUID().uuidString, tool: params["tool"] as? String ?? "",
                                     input: params["arguments"] as? [String: Any] ?? [:], agent: "Codex",
                                     element: { browserElement?($0) })
        }
        if let card {
            asks.append(Ask(number: number, request: request, card: card))
        } else {
            respond(number, request.deny)
            notice(request.refusal)
        }
    }

    /// Codex reports a subagent's turns like its own, with the subagent's thread.
    private func followSubagents(_ method: String, _ params: [String: Any], _ connection: Connection) {
        guard let threadID, let thread = params["threadId"] as? String, thread != threadID else { return }
        let turn = (params["turn"] as? [String: Any])?["id"] as? String
        switch method {
        case "turn/started": connection.subagentTurns[thread] = turn
        case "turn/completed" where connection.subagentTurns[thread] == turn: connection.subagentTurns[thread] = nil
        default: return
        }
        updateBusy()
    }

    /// Changes and ends of open requests, also of those from subagents.
    private func followRequests(_ method: String, _ params: [String: Any], _ connection: Connection) {
        let item = params["item"] as? [String: Any]
        switch method {
        case "serverRequest/resolved":
            guard let number = params["requestId"] as? NSObject else { return }
            close { ($0.number as? NSObject) == number }

        case "turn/completed":
            guard let thread = params["threadId"] as? String, let turn = (params["turn"] as? [String: Any])?["id"] as? String else { return }
            close { ask in
                let its = ask.request.params["turnId"] as? String
                return ask.number != nil && ask.request.params["threadId"] as? String == thread && (its == nil || its == turn)
            }

        case "item/started" where item?["type"] as? String == "fileChange", "item/fileChange/patchUpdated":
            let key = CodexRequest.itemKey(params)
            let changes = (item ?? params)["changes"] as? [[String: Any]]
            connection.fileChanges[key] = changes
            for ask in asks where ask.request.isFileChange && CodexRequest.itemKey(ask.request.params) == key {
                let request = CodexRequest(ask.request.method, ask.request.params, changes: changes, card: ask.card.id)
                if var card = request.card, let index = asks.firstIndex(where: { $0.card.id == card.id }) {
                    card.version = ask.card.version + (card.blocks == ask.card.blocks ? 0 : 1)
                    asks[index].request = request
                    asks[index].card = card
                } else {
                    close { $0.card.id == ask.card.id }
                    if let number = ask.number { respond(number, request.deny) }
                    notice(request.refusal)
                }
            }

        case "item/completed" where item?["type"] as? String == "fileChange":
            connection.fileChanges[CodexRequest.itemKey(params)] = nil

        default:
            break
        }
    }

    /// Codex may have been set up to use another level than the one asked for.
    /// Nothing is sent then; the next message goes with the level that shows.
    private func otherLevel(_ result: [String: Any], _ connection: Connection) -> String? {
        let asked = connection.permission, reported = PermissionMode(codex: result)
        connection.permission = reported
        if let sandbox = result["sandbox"] as? [String: Any], sandbox["type"] as? String == "workspaceWrite" { connection.workspace = sandbox }
        if permission == asked { permission = reported } // Else picked since then.
        guard let asked, asked != .account, asked != reported else { return nil }
        let policy = result["approvalPolicy"] as? String, reviewer = result["approvalsReviewer"] as? String
        let sandbox = (result["sandbox"] as? [String: Any])?["type"] as? String
        return "Nothing was sent, because Codex did not confirm \"\(asked.title)\". "
            + "It reports approval \"\(policy ?? "unknown")\", reviewer \"\(reviewer ?? "unknown")\" and sandbox \"\(sandbox ?? "unknown")\"."
    }

    private func replied(to request: Request, _ result: [String: Any], error: String?, _ connection: Connection) {
        switch request {
        case .initialize:
            if let error { return fail(error) }
            connection.write(["method": "initialized"])
            openThread()
        case .account:
            if let error { return fail(error) }
            guard let level = PermissionMode.codexStart(like: result) else {
                return fail("Nothing was sent, because Codex did not report the account's permissions.")
            }
            resumeThread(level)
        case .start, .resume:
            if let error {
                guard case .resume = request, SessionHistory.isGone(error) else { return fail(error) }
                // Stopped before Codex saved anything.
                if !saved { return startThread() }
                connection.close()
                ended = true
                let unsent = Draft.joined(take { _ in true })
                turn.stopped = true
                updateBusy()
                onResumeFailed?(ResumeFailure(reason: error, unsent: unsent.text, attachments: unsent.attachments,
                                              skills: unsent.skills, acceptedBefore: accepted))
                return
            }
            guard let id = (result["thread"] as? [String: Any])?["id"] as? String else {
                return fail("Codex did not open the conversation.")
            }
            if let reason = otherLevel(result, connection) { return fail(reason) }
            if threadID != id { threadID = id }
            connection.ready = true
            sendNext()
        case .turn(let message, let before):
            if let error {
                connection.permission = before // So the next message asks for the level again.
                giveBack { $0.id == message }
                notice(error)
                if currentTurn == nil, outbox.isEmpty { turn.stopped = true }
            } else {
                accepted = true
                let id = (result["turn"] as? [String: Any])?["id"] as? String
                if let index = outbox.firstIndex(where: { $0.id == message }) {
                    // The reply can come after the end of its turn.
                    if id != lastTurn {
                        if outbox[index].state == .sent { outbox[index].state = .accepted }
                    } else if lastTurnCompleted {
                        outbox.remove(at: index)
                    } else {
                        giveBack { $0.id == message } // The turn did not get to it.
                    }
                }
                if let id, id != lastTurn, id != currentTurn {
                    currentTurn = id
                    connection.turnStarted = false
                }
            }
            if connection.stopping, currentTurn == nil { return finishStop(connection) }
            updateBusy()
            sendNext()
        case .interrupt:
            break
        }
    }

    private func notified(_ method: String, _ params: [String: Any], _ connection: Connection) {
        switch method {
        case "thread/settings/updated":
            guard let settings = params["threadSettings"] as? [String: Any] else { return }
            let reported = PermissionMode(codex: settings)
            // Not over a level that was picked for the next message.
            if permission == connection.permission { permission = reported }
            connection.permission = reported

        case "thread/tokenUsage/updated":
            let usage = params["tokenUsage"] as? [String: Any]
            guard let used = ((usage?["last"] as? [String: Any])?["totalTokens"] as? NSNumber)?.doubleValue,
                  let window = (usage?["modelContextWindow"] as? NSNumber)?.doubleValue, window > 0 else { return contextUsed = nil }
            contextUsed = min(100, max(0, Int((used * 100 / window).rounded())))

        case "turn/started":
            guard let id = (params["turn"] as? [String: Any])?["id"] as? String, id != lastTurn else { return }
            currentTurn = id
            connection.turnStarted = true
            // A subagent may have kept the tab working since a turn that failed.
            if !connection.stopping { turn.stopped = false }
            connection.errorTail = "" // Nothing from before explains a later end.
            if connection.stopping { interruptTurn(on: connection) }
            updateBusy()

        case "item/agentMessage/delta":
            guard let id = params["itemId"] as? String, let text = params["delta"] as? String else { return }
            if let index = items.lastIndex(where: { $0.toolID == id }) {
                items[index].text += text
            } else {
                items.append(ChatItem(kind: .assistant, text: text, toolID: id))
            }

        case "item/started", "item/completed":
            guard let item = params["item"] as? [String: Any] else { return }
            if item["type"] as? String == "userMessage" {
                let id = item["clientId"] as? String
                if let index = outbox.firstIndex(where: { $0.id.uuidString == id }) {
                    if outbox[index].draft.attachments.isEmpty { outbox.remove(at: index) } else { outbox[index].state = .taken }
                }
                return
            }
            outbox.removeAll { $0.state == .taken }
            // Codex has saved the message before it begins to answer.
            saved = true
            if !answered { answered = true }
            // Its card shows the question; the text follows when the card closes.
            if let id = item["id"] as? String, askedItems.contains(id) { return }
            if let id = item["id"] as? String, !connection.stopping,
               let request = CodexRequest(questionIn: item), let card = request.card {
                askedItems.insert(id)
                items.removeAll { $0.toolID == id }
                asks.append(Ask(number: nil, request: request, card: card))
                return
            }
            guard let new = SessionHistory.codexItem(item, done: method == "item/completed", stopped: turn.stopped) else { return }
            if let id = new.toolID, let index = items.lastIndex(where: { $0.toolID == id }) {
                items[index].text = new.text
                items[index].input = new.input
                items[index].output = new.output
                items[index].state = new.state
                items[index].activity = new.activity
            } else {
                items.append(new)
            }

        case "error":
            // Codex reports every retry; only the last error ends the turn.
            guard params["willRetry"] as? Bool != true else { return }
            explain(params["error"], turn: params["turnId"] as? String)

        case "turn/completed":
            guard let ended = params["turn"] as? [String: Any], let id = ended["id"] as? String else { return }
            let status = ended["status"] as? String
            lastTurn = id
            lastTurnCompleted = status == "completed"
            guard currentTurn == nil || currentTurn == id else { return }
            if status == "failed" { explain(ended["error"], turn: id) }
            if status == "completed" {
                currentTurn = nil
                if !turn.stopped { items.addTime(milliseconds: ended["durationMs"] as? Int) }
                outbox.removeAll { $0.state == .accepted || $0.state == .taken }
            } else {
                turn.stopped = true
                endTurn()
                // Codex forgets messages that the turn did not get to.
                giveBack { $0.state == .accepted || $0.state == .taken && status == "failed" }
                outbox.removeAll { $0.state == .taken }
            }
            // While stopping, a message on its way may still start a turn.
            if connection.stopping, !outbox.contains(where: { $0.state == .sent }) { return finishStop(connection) }
            updateBusy()
            sendNext() // One that waited for its own level.

        default:
            break
        }
    }

    /// One notice for each turn.
    private func explain(_ error: Any?, turn id: String?) {
        guard id == nil || explainedTurn != id else { return }
        explainedTurn = id
        notice((error as? [String: Any])?["message"] as? String ?? "The turn failed.")
    }
}

/// Something Codex asks for: its card, and the replies for the card's buttons.
/// What cannot be shown completely has no card and must be refused.
private struct CodexRequest {
    typealias Block = ApprovalRequest.Block

    let method: String
    let params: [String: Any]
    private(set) var card: ApprovalRequest?
    /// Why there is no card.
    private(set) var refusal = ""
    private(set) var allow: [String: Any] = [:]
    /// Also the reply to a refused request. Nil stands for an error.
    private(set) var deny: [String: Any]?
    private(set) var questions: [(key: String, title: String, options: [[String: String]])] = []
    /// The questions with their choices.
    private(set) var questionText = ""

    var isFileChange: Bool { method == "item/fileChange/requestApproval" }

    /// An item is only unique together with its thread.
    static func itemKey(_ params: [String: Any]) -> String {
        let id = params["itemId"] ?? (params["item"] as? [String: Any])?["id"]
        return "\(params["threadId"] as? String ?? "")/\(id as? String ?? "")"
    }

    /// `changes` belong to the request's item. `card` is the id of the card that this replaces.
    init(_ method: String, _ params: [String: Any], changes: [[String: Any]]?, card id: String = UUID().uuidString) {
        self.method = method
        self.params = params
        func text(_ key: String) -> String? { (params[key] as? String).flatMap { $0.isEmpty ? nil : $0 } }
        func makeCard(_ title: String, _ blocks: [Block], reason: String? = nil, folder: String = "", always: Bool = false) -> ApprovalRequest {
            ApprovalRequest(id: id, toolName: method, input: [:], suggestions: always ? ["acceptForSession"] : [],
                            title: "Allow Codex to \(title)?", reason: reason ?? text("reason") ?? "", folder: folder, blocks: blocks)
        }

        switch method {
        case "item/tool/call":
            if AgentBrowser.Action(tool: params["tool"] as? String ?? "", arguments: params["arguments"]) != nil {
                // `CodexChat` makes its card, which needs the page.
                deny = Self.toolResult(AgentBrowser.declined, success: false)
                return
            }
            deny = Self.toolResult(OpenChat.declined, success: false)
            guard params["tool"] as? String == OpenChat.tool, let message = OpenChat.message(params["arguments"]) else {
                deny = Self.toolResult("Only open_chat with a message is supported.", success: false)
                refusal = "Refused a tool call from Codex that AgentPier does not support."
                return
            }
            card = OpenChat.request(id: id, message: message)

        case "item/commandExecution/requestApproval":
            allow = ["decision": "accept"]
            deny = ["decision": "decline"]
            let kind = params["kind"] as? String ?? "command"
            guard let command = text("command"), let folder = text("cwd"), ["command", "writeStdin"].contains(kind) else {
                refusal = "Refused a command from Codex, because Codex did not say what would run and where."
                return
            }
            var blocks = [Block(text: command)]
            let network = Self.value(params["networkApprovalContext"])
            if let network {
                guard let network = network as? [String: Any], let host = network["host"] as? String, !host.isEmpty else {
                    refusal = "Refused a command from Codex, because AgentPier cannot show the network access it needs."
                    return
                }
                let scheme = network["protocol"] as? String
                blocks.append(Block(label: "Network", text: scheme.map { "\(host) (\($0))" } ?? host))
            }
            if let extra = Self.value(params["additionalPermissions"]) {
                guard let access = Self.access(extra) else {
                    refusal = "Refused a command from Codex, because AgentPier cannot show all the access it needs."
                    return
                }
                blocks += access
            }
            // For a host, "for this session" would cover other commands too.
            let more = (params["availableDecisions"] as? [Any] ?? []).contains { !["accept", "decline", "cancel"].contains($0 as? String) }
            card = kind == "command"
                ? makeCard("run this command", blocks, folder: folder, always: more && network == nil)
                : makeCard("type this into a running command", blocks, folder: folder)

        case "item/fileChange/requestApproval":
            allow = ["decision": "accept"]
            deny = ["decision": "decline"]
            guard var blocks = Self.files(changes) else {
                refusal = "Refused a file change from Codex, because AgentPier did not receive the whole change."
                return
            }
            if let root = Self.value(params["grantRoot"]) {
                guard let root = root as? String, !root.isEmpty else {
                    refusal = "Refused a file change from Codex, because AgentPier cannot show the folder it needs."
                    return
                }
                blocks.append(Block(label: "Write to this whole folder, possibly until this Codex session ends", text: root))
            }
            card = makeCard("change these files", blocks)

        case "item/permissions/requestApproval":
            deny = ["permissions": [String: Any](), "scope": "turn"]
            guard let wanted = params["permissions"] as? [String: Any], let blocks = Self.access(wanted), !blocks.isEmpty else {
                refusal = "Refused more access for Codex, because AgentPier cannot show all of it."
                return
            }
            allow = ["permissions": wanted.filter { Self.value($0.value) != nil }, "scope": "turn"]
            card = makeCard("have more access for this turn", blocks, folder: text("cwd") ?? "")

        case "mcpServer/elicitation/request":
            allow = ["action": "accept", "content": [String: Any](), "_meta": NSNull()]
            deny = ["action": "decline", "content": NSNull(), "_meta": NSNull()]
            let server = text("serverName") ?? "a connected tool"
            if params["mode"] as? String == "url" {
                refusal = "Refused to open a website for \(server): \(text("url") ?? "unknown address")"
                return
            }
            let schema = params["requestedSchema"] as? [String: Any]
            guard params["mode"] as? String == "form", let fields = schema?["properties"] as? [String: Any], fields.isEmpty else {
                refusal = "Refused a form from \(server), because AgentPier cannot fill in forms."
                return
            }
            let meta = params["_meta"] as? [String: Any] ?? [:], kind = Self.value(meta["codex_approval_kind"])
            guard let message = text("message"), text("serverName") != nil else {
                refusal = "Refused a request from \(server), because it does not say what it is for."
                return
            }
            // The tool asks by itself, while it runs.
            guard let kind else {
                card = makeCard("use \(server)", [], reason: message)
                return
            }
            let inputs = Self.value(meta["tool_params"]) ?? [String: Any]()
            guard kind as? String == "mcp_tool_call", let tool = meta["tool_name"] as? String, !tool.isEmpty,
                  let shown = ApprovalRequest.json(inputs) else {
                refusal = "Refused a request from \(server), because AgentPier cannot show all of it."
                return
            }
            let none = (inputs as? [String: Any])?.isEmpty == true
            card = makeCard("use \(server): \(tool)", [Block(label: "Inputs", text: none ? "None" : shown)], reason: message)

        case "item/tool/requestUserInput":
            let asked = params["questions"] as? [[String: Any]] ?? []
            if asked.contains(where: { $0["isSecret"] as? Bool == true }) {
                refusal = "Refused a question from Codex, because it asks for a secret."
                return
            }
            let read = asked.compactMap { question -> (key: String, title: String, options: [[String: String]])? in
                guard let key = question["id"] as? String, let title = question["question"] as? String, !title.isEmpty else { return nil }
                let options = question["options"] as? [[String: Any]] ?? []
                return (key, title, options.compactMap { option in
                    (option["label"] as? String).map { ["label": $0, "description": option["description"] as? String ?? ""] }
                })
            }
            guard !read.isEmpty, read.count == asked.count, Set(read.map(\.key)).count == read.count else {
                refusal = "Refused a question from Codex that AgentPier cannot show."
                return
            }
            deny = ["answers": [String: Any]()]
            ask(read, id: id)

        case "account/chatgptAuthTokens/refresh":
            refusal = "Refused to renew the sign-in for Codex. Sign in with the Codex CLI."

        default:
            refusal = "Refused a request from Codex that AgentPier does not support: \(method)"
        }
    }

    /// The call for the browser tab that this request is, if it is one.
    var browserAction: AgentBrowser.Action? {
        guard method == "item/tool/call" else { return nil }
        return AgentBrowser.Action(tool: params["tool"] as? String ?? "", arguments: params["arguments"])
    }

    static func toolResult(_ text: String, success: Bool) -> [String: Any] {
        ["success": success, "contentItems": [["type": "inputText", "text": text]]]
    }

    /// A question inside an answer. Nil if the answer has none that can be shown.
    init?(questionIn item: [String: Any]) {
        guard item["type"] as? String == "agentMessage", let asked = item["questions"] as? [[String: Any]], !asked.isEmpty else { return nil }
        let titles = asked.compactMap { $0["title"] as? String }.filter { !$0.isEmpty }
        guard titles.count == asked.count else { return nil }
        method = ""
        params = [:]
        ask(asked.indices.map { index in
            ("\(index)", titles[index], (asked[index]["options"] as? [String] ?? []).map { ["label": $0] })
        }, id: UUID().uuidString)
        if let text = item["text"] as? String, !text.isEmpty { questionText = text }
    }

    /// The shape that Claude's questions have, so that both use one card.
    private mutating func ask(_ questions: [(key: String, title: String, options: [[String: String]])], id: String) {
        self.questions = questions
        questionText = questions.map { question in
            ([question.title] + question.options.map { "- \($0["label"] ?? "")" }).joined(separator: "\n")
        }.joined(separator: "\n\n")
        let input = questions.map { ["key": $0.key, "question": $0.title, "options": $0.options] as [String: Any] }
        card = ApprovalRequest(id: id, toolName: ApprovalRequest.question, input: ["questions": input], suggestions: [], title: "")
    }

    /// Nil for JSON's null as well.
    private static func value(_ any: Any?) -> Any? { any is NSNull ? nil : any }

    /// Every file and what happens to it. Nil if that is not clear.
    private static func files(_ changes: [[String: Any]]?) -> [Block]? {
        guard let changes, !changes.isEmpty else { return nil }
        var blocks: [Block] = []
        for change in changes {
            guard let path = change["path"] as? String, !path.isEmpty, var diff = change["diff"] as? String,
                  let kind = change["kind"] as? [String: Any] else { return nil }
            if diff.last == "\n" { diff.removeLast() } // Not an empty line.
            switch kind["type"] as? String {
            case "add": blocks.append(Block(label: "Add \(path)", text: diff, kind: .added))
            case "delete": blocks.append(Block(label: "Delete \(path)", text: diff, kind: .removed))
            case "update":
                guard let target = value(kind["move_path"]) else {
                    blocks.append(Block(label: "Change \(path)", text: diff))
                    continue
                }
                guard let target = target as? String, !target.isEmpty else { return nil }
                blocks.append(Block(label: "Move \(path) to \(target)", text: diff))
            default: return nil
            }
        }
        return blocks
    }

    /// Everything that a permission profile opens. Nil if a part of it is unknown.
    private static func access(_ profile: Any) -> [Block]? {
        /// The parts that are set, if all of them are known.
        func parts(_ any: Any?, _ known: Set<String>) -> [String: Any]? {
            guard let any = value(any) else { return [:] }
            guard let set = (any as? [String: Any])?.filter({ value($0.value) != nil }) else { return nil }
            return known.isSuperset(of: set.keys) ? set : nil
        }
        guard let profile = parts(profile, ["network", "fileSystem"]),
              let network = parts(profile["network"], ["enabled"]),
              let files = parts(profile["fileSystem"], ["read", "write", "entries", "globScanMaxDepth"]) else { return nil }
        var blocks: [Block] = []
        if let enabled = network["enabled"] {
            guard let enabled = enabled as? Bool else { return nil }
            if enabled { blocks.append(Block(label: "Network", text: "Any address")) }
        }
        var paths: [String: [String]] = [:]
        func add(_ path: String, _ access: String) {
            if paths[access]?.contains(path) != true { paths[access, default: []].append(path) }
        }
        for access in ["read", "write"] {
            guard let list = files[access] else { continue }
            guard let list = list as? [String] else { return nil }
            list.forEach { add($0, access) }
        }
        if let entries = files["entries"] {
            guard let entries = entries as? [[String: Any]] else { return nil }
            for entry in entries {
                guard let path = (entry["path"] as? [String: Any]).flatMap(place), let access = entry["access"] as? String,
                      ["read", "write", "deny"].contains(access) else { return nil }
                add(path, access)
            }
        }
        for (access, label) in [("read", "Read"), ("write", "Read and write"), ("deny", "No access")] {
            if let list = paths[access], !list.isEmpty { blocks.append(Block(label: label, text: list.joined(separator: "\n"))) }
        }
        if let depth = files["globScanMaxDepth"] {
            guard let depth = depth as? Int else { return nil }
            blocks.append(Block(label: "Patterns", text: "Up to \(depth) folders deep"))
        }
        return blocks
    }

    private static func place(_ path: [String: Any]) -> String? {
        switch path["type"] as? String {
        case "path": return path["path"] as? String
        case "glob_pattern": return (path["pattern"] as? String).map { "\($0) (pattern)" }
        case "special":
            guard let special = path["value"] as? [String: Any] else { return nil }
            switch special["kind"] as? String {
            case "root": return "/ (the whole Mac)"
            case "minimal": return "System files that commands need"
            case "project_roots":
                guard let sub = value(special["subpath"]) else { return "The project folder" }
                return (sub as? String).map { "\($0) in the project folder" }
            case "tmpdir": return "The temporary folder ($TMPDIR)"
            case "slash_tmp": return "/tmp"
            default: return nil
            }
        default: return nil
        }
    }
}
