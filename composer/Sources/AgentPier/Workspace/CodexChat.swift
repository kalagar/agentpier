import Foundation
import Observation

/// The conversation is gone, or the agent cannot resume it.
struct ResumeFailure {
    /// In the agent's words.
    var reason: String
    /// The messages that did not reach the conversation.
    var unsent: String
    /// The conversation took an earlier message from the same chat.
    var acceptedBefore = false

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
    var onReturned: ((_ texts: [String], _ accepted: Bool) -> Void)? { get set }
    /// Called with a suggested next message, and with nil when it is outdated.
    var onSuggestion: ((String?) -> Void)? { get set }
    /// Messages in `items` that the conversation does not have yet.
    var undelivered: [String] { get }
    /// False when the message was not accepted, so the caller keeps the draft.
    func send(_ text: String) -> Bool
    func interrupt()
    func stop()
    func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?)
    func deny(_ request: ApprovalRequest)
}

extension AgentChat {
    var busy: Bool { turn.busy }
    // Claude takes every message, or ends.
    var onReturned: ((_ texts: [String], _ accepted: Bool) -> Void)? { get { nil } set {} }
    var undelivered: [String] { [] }
    // Codex makes no suggestions.
    var onSuggestion: ((String?) -> Void)? { get { nil } set {} }
}

/// Drives one `codex app-server` process, started by the first message. After
/// Stop or a crash, the next message starts another one, which resumes the
/// conversation. Commands run in the workspace-write sandbox (project folder only).
@MainActor
@Observable
final class CodexChat: AgentChat {
    /// Shown by the message field. Keep in step with `permissions`.
    static let permissionNote = "Codex edits files in this project and runs commands without asking."
    private static let permissions: [String: Any] = ["approvalPolicy": "never", "sandbox": "workspace-write"]
    /// Changed only by the self-check.
    static var replyTimeout: Duration = .seconds(20)

    private(set) var items: [ChatItem] = []
    let approvals: [ApprovalRequest] = []
    private(set) var turn = TurnState()
    private(set) var ended = false
    private(set) var answered = false
    @ObservationIgnored var onResumeFailed: ((ResumeFailure) -> Void)?
    @ObservationIgnored var onReturned: ((_ texts: [String], _ accepted: Bool) -> Void)?

    @ObservationIgnored private let agent: AgentID
    @ObservationIgnored private let directory: String
    @ObservationIgnored private let model: String?
    @ObservationIgnored private let effort: String?
    @ObservationIgnored private let tab: UUID
    private var threadID: String?
    var sessionID: String? { threadID }

    /// A message that Codex has not confirmed as part of the conversation.
    private struct Message {
        enum State { case waiting, sent, accepted }
        /// Of its `ChatItem`; Codex repeats it when it saves the message.
        let id: UUID
        let text: String
        var state = State.waiting
    }
    private var outbox: [Message] = []
    var undelivered: [String] { outbox.map(\.text) }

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

    init(agent: AgentID, directory: String, model: String?, effort: String?, prompt: String, tab: UUID, resuming id: String? = nil) {
        threadID = id
        saved = id != nil
        self.agent = agent
        self.directory = directory
        self.model = model
        self.effort = effort
        self.tab = tab
        send(prompt)
    }

    @discardableResult
    func send(_ text: String) -> Bool {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !ended else { return false }
        let item = ChatItem(kind: .user, text: text)
        items.append(item)
        outbox.append(Message(id: item.id, text: text))
        updateBusy()
        if connection == nil { connect() } else { sendNext() }
        return true
    }

    /// Codex leaves the running command alone when a turn is interrupted, but
    /// ends it with its own process. So Stop does both.
    func interrupt() {
        guard busy else { return }
        turn.stopped = true
        giveBack { $0.state == .waiting }
        guard let connection, !connection.closing else { return updateBusy() }
        guard !connection.stopping else { return }
        connection.stopping = true
        guard connection.ready else { return finishStop(connection) }
        interruptTurn(on: connection)
        after(.milliseconds(1500)) { [weak self] in
            if !connection.closing { self?.finishStop(connection) }
        }
    }

    func stop() {
        ended = true
        guard let connection else { return }
        connection.close()
        // Now, because the app may be about to quit. This ends commands too.
        if connection.process.isRunning { connection.process.terminate() }
    }

    func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {}
    func deny(_ request: ApprovalRequest) {}

    // MARK: State

    private func updateBusy() {
        let working = currentTurn != nil || outbox.contains { $0.state != .accepted }
        if turn.busy != working { turn.busy = working }
    }

    private func notice(_ text: String) { items.append(ChatItem(kind: .notice, text: text)) }

    private func after(_ time: Duration, _ body: @escaping @MainActor () -> Void) {
        Task {
            try? await Task.sleep(for: time)
            body()
        }
    }

    private func take(_ which: (Message) -> Bool) -> [String] {
        let taken = outbox.filter(which)
        guard !taken.isEmpty else { return [] }
        outbox.removeAll(where: which)
        items.removeAll { item in taken.contains { $0.id == item.id } }
        return taken.map(\.text)
    }

    /// Moves messages from the chat back to the input.
    private func giveBack(_ which: (Message) -> Bool = { _ in true }) {
        let texts = take(which)
        // A message that still waits may be accepted.
        if !texts.isEmpty { onReturned?(texts, accepted || !outbox.isEmpty) }
    }

    /// The turn ended early, by Stop or because Codex is gone.
    private func endTurn() {
        currentTurn = nil
        for index in items.indices where items[index].kind == .tool && items[index].output == nil {
            items[index].output = SessionHistory.unfinished
            items[index].failed = true
        }
    }

    private func finishStop(_ connection: Connection) {
        connection.close()
        endTurn()
        // Messages sent after Stop wait for the next process.
        giveBack { $0.state != .waiting }
        turn.busy = false
        updateBusy()
    }

    /// Ends the connection, but not the tab.
    private func fail(_ reason: String) {
        connection?.close()
        endTurn()
        giveBack()
        notice(reason)
        turn.stopped = true
        updateBusy()
    }

    // MARK: Process

    private enum Request { case initialize, start, resume, turn(UUID), interrupt }

    @MainActor
    private final class Connection {
        let process = Process()
        let input = Pipe()
        var buffer = Data()
        var errorTail = ""
        /// Output and errors; the reason for an end is in the errors.
        var openPipes = 2
        var requests: [Int: Request] = [:]
        var lastRequest = 0
        /// The conversation is open and takes messages.
        var ready = false
        /// Codex has announced the current turn; before that it cannot be interrupted.
        var turnStarted = false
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
            request(.initialize, "initialize", ["clientInfo": ["name": "agentpier", "title": "AgentPier", "version": "1.0"]])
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
        if connection.stopping, !expected {
            finishStop(connection)
        } else if !expected, busy {
            fail(connection.reason ?? "Codex stopped before finishing.")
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
            if self.currentTurn != nil { return self.expectReply(to: id, on: connection) }
            self.fail("Codex did not answer.")
        }
    }

    /// Without the folder: naming it makes Codex mark the project as trusted in
    /// `config.toml`. The process already runs there.
    private func startThread() { request(.start, "thread/start", Self.permissions) }

    private func openThread() {
        guard let threadID else { return startThread() }
        let conversation: [String: Any] = ["threadId": threadID, "cwd": directory, "excludeTurns": true]
        request(.resume, "thread/resume", Self.permissions.merging(conversation) { $1 })
    }

    /// One at a time, so that messages keep their order. Codex adds a message to
    /// the running turn, or starts one.
    private func sendNext() {
        guard let connection, connection.ready, !connection.stopping, !connection.closing, let threadID,
              !outbox.contains(where: { $0.state == .sent }),
              let index = outbox.firstIndex(where: { $0.state == .waiting }) else { return }
        outbox[index].state = .sent
        let message = outbox[index]
        var params: [String: Any] = ["threadId": threadID, "clientUserMessageId": message.id.uuidString,
                                     "input": [["type": "text", "text": message.text]]]
        params["model"] = model
        params["effort"] = effort
        request(.turn(message.id), "turn/start", params)
    }

    private func interruptTurn(on connection: Connection) {
        guard connection.turnStarted, let threadID, let currentTurn else { return }
        // An error only means that the turn is over.
        request(.interrupt, "turn/interrupt", ["threadId": threadID, "turnId": currentTurn])
    }

    // MARK: Messages from Codex

    private func handle(_ message: [String: Any], from connection: Connection) {
        if let method = message["method"] as? String {
            if let id = message["id"] {
                connection.write(["id": id, "error": ["code": -32601, "message": "AgentPier does not support this request."]])
            } else if let params = message["params"] as? [String: Any], let threadID, params["threadId"] as? String == threadID {
                // Subagents have their own threads, which stay hidden.
                notified(method, params, connection)
            }
        } else if let id = message["id"] as? Int, let request = connection.requests.removeValue(forKey: id) {
            let error = (message["error"] as? [String: Any]).map { $0["message"] as? String ?? "Codex refused the request." }
            replied(to: request, message["result"] as? [String: Any] ?? [:], error: error, connection)
        }
    }

    private func replied(to request: Request, _ result: [String: Any], error: String?, _ connection: Connection) {
        switch request {
        case .initialize:
            if let error { return fail(error) }
            connection.write(["method": "initialized"])
            openThread()
        case .start, .resume:
            if let error {
                guard case .resume = request, SessionHistory.isGone(error) else { return fail(error) }
                // Stopped before Codex saved anything.
                if !saved { return startThread() }
                connection.close()
                ended = true
                let unsent = take { _ in true }
                turn.stopped = true
                updateBusy()
                onResumeFailed?(ResumeFailure(reason: error, unsent: unsent.joined(separator: "\n\n"), acceptedBefore: accepted))
                return
            }
            guard let id = (result["thread"] as? [String: Any])?["id"] as? String else {
                return fail("Codex did not open the conversation.")
            }
            if threadID != id { threadID = id }
            connection.ready = true
            sendNext()
        case .turn(let message):
            if let error {
                giveBack { $0.id == message }
                notice(error)
                if currentTurn == nil, outbox.isEmpty { turn.stopped = true }
            } else {
                accepted = true
                let id = (result["turn"] as? [String: Any])?["id"] as? String
                if let index = outbox.firstIndex(where: { $0.id == message }) {
                    // The reply can come after the end of its turn.
                    if id != lastTurn {
                        outbox[index].state = .accepted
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
        case "turn/started":
            guard let id = (params["turn"] as? [String: Any])?["id"] as? String, id != lastTurn else { return }
            currentTurn = id
            connection.turnStarted = true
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
                outbox.removeAll { $0.id.uuidString == id }
                return
            }
            // Codex has saved the message before it begins to answer.
            saved = true
            if !answered { answered = true }
            guard let new = SessionHistory.codexItem(item, done: method == "item/completed") else { return }
            if let id = new.toolID, let index = items.lastIndex(where: { $0.toolID == id }) {
                items[index].text = new.text
                items[index].input = new.input
                items[index].output = new.output
                items[index].failed = new.failed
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
                outbox.removeAll { $0.state == .accepted }
            } else {
                if status == "interrupted" { turn.stopped = true }
                endTurn()
                // Codex forgets messages that the turn did not get to.
                giveBack { $0.state == .accepted }
            }
            // While stopping, a message on its way may still start a turn.
            if connection.stopping, !outbox.contains(where: { $0.state == .sent }) { return finishStop(connection) }
            updateBusy()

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
