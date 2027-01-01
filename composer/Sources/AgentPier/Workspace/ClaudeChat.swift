import Foundation
import Observation

struct ChatItem: Identifiable {
    enum Kind {
        case user, assistant, tool, notice
        /// A line across the chat: the app closed while the agent worked.
        case stopped
        /// A quiet message; `gone` also offers a new chat.
        case info, gone
        /// How long a turn took.
        case time
    }
    let id = UUID()
    let kind: Kind
    var text: String
    var toolID: String?
    var toolName = ""
    var input: [String: Any] = [:]
    var output: String?
    var state = ToolState.running
    var activity: ToolActivity?
    var failed: Bool { state == .failed }
    /// The answer on a card, which was not written in the message box.
    var isAnswer = false
    /// A notice that the agent never started, so no session ran.
    var failedStart = false
    /// Only where the app knows that no message reached the agent.
    var notSent = false
    /// The names of the files and images of the user's message.
    var attachments: [String] = []
    /// The text, or else what was attached.
    var title: String { text.isEmpty ? attachments.joined(separator: ", ") : text }
}

/// A tool call (or a question) waiting for the user's answer.
struct ApprovalRequest: Identifiable {
    /// A box on the card: a command, a file, or some access.
    struct Block: Equatable {
        enum Kind { case plain, added, removed, markdown }
        var label = ""
        var text: String
        var kind = Kind.plain
    }
    let id: String
    let toolName: String
    let input: [String: Any]
    /// Not empty when Always Allow is offered.
    let suggestions: [Any]
    var title: String
    var reason = ""
    var folder = ""
    var blocks: [Block] = []
    /// Counts changes of the content while the card is open.
    var version = 0
    var offersAllow = true
    /// Names exactly what the card shows.
    var shownID: String { "\(id)/\(version)" }

    /// A question has `questions` in its input instead of blocks. Each has a
    /// `question`, `options`, and for Codex a `key` for its answer.
    static let question = "AskUserQuestion"
    var isQuestion: Bool { toolName == Self.question }

    /// What a tool is about to do, or did: command, file, or diff.
    static func blocks(_ input: [String: Any]) -> [Block] {
        if let command = input["command"] as? String { return [Block(text: command)] }
        if let old = input["old_string"] as? String, let new = input["new_string"] as? String {
            return [Block(text: old, kind: .removed), Block(text: new, kind: .added)]
        }
        if let content = input["content"] as? String { return [Block(text: content, kind: .added)] }
        if let plan = input["plan"] as? String { return [Block(text: plan, kind: .markdown)] }
        return input.isEmpty ? [] : json(input).map { [Block(text: $0)] } ?? []
    }

    static func json(_ value: Any) -> String? {
        guard JSONSerialization.isValidJSONObject(value),
              let data = try? JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    static func summary(_ input: [String: Any]) -> String {
        for key in ["file_path", "description", "command", "pattern", "url", "query", "skill"] {
            if let value = input[key] as? String { return value }
        }
        return ""
    }
}

extension ApprovalRequest {
    /// From Claude.
    init(id: String, toolName: String, input: [String: Any], suggestions: [Any]) {
        let blocks = Self.blocks(input), summary = Self.summary(input)
        self.init(id: id, toolName: toolName, input: input, suggestions: suggestions,
                  title: toolName == "Bash" ? "Allow Claude to run this command?" : "Allow Claude to use \(toolName)?",
                  reason: blocks.contains { $0.text == summary } ? "" : summary, blocks: blocks)
    }
}

/// Why a chat did not start.
private struct Refused: LocalizedError {
    var errorDescription: String?
}

/// Drives one `claude -p` process over stream-json, replacing the terminal UI.
@MainActor
@Observable
final class ClaudeChat: AgentChat, McpLine {
    private(set) var items: [ChatItem] = []
    private(set) var edits: [AgentEdit] = []
    @ObservationIgnored private var editLog = EditLog()
    private(set) var approvals: [ApprovalRequest] = []
    private(set) var turn = TurnState()
    private(set) var ended = false
    private(set) var sessionID: String?
    private(set) var answered = false
    private(set) var contextUsed: Int?
    /// The newest question about the context, without an answer yet.
    @ObservationIgnored private var contextRequest: String?
    /// The process opened a turn, so it started, with or without an answer.
    private var opened = false
    /// The chosen mode, then whatever Claude reports.
    private(set) var permission: PermissionMode?
    @ObservationIgnored private var permissionRequests = Set<String>()
    /// The side questions without an answer yet, by request.
    @ObservationIgnored private var asides: [String: CheckedContinuation<String, Error>] = [:]
    /// The requests about MCP servers without an answer yet.
    @ObservationIgnored private var mcpCalls: [String: CheckedContinuation<[String: Any], Error>] = [:]
    @ObservationIgnored var onResumeFailed: ((ResumeFailure) -> Void)?
    @ObservationIgnored var onReturned: ((_ drafts: [Draft], _ accepted: Bool) -> Void)?
    @ObservationIgnored var onSuggestion: ((String?) -> Void)?
    @ObservationIgnored var onOpenChat: ((String) async -> String?)?
    @ObservationIgnored var onSendToOther: ((String) -> String?)?
    @ObservationIgnored var onBrowser: ((AgentBrowser.Action) async -> AgentBrowser.Answer)?
    /// The element of the agent's tab with that number, for the card.
    @ObservationIgnored var browserElement: ((Int) -> String?)?
    /// The JSON-RPC ids of the open cards for a new chat, by request.
    @ObservationIgnored private var openCalls: [String: Any] = [:]

    /// A message with attachments or a command that Claude has not begun to
    /// answer. Other text needs no such care: Claude takes it, or ends.
    private struct InFlight {
        /// Of its `ChatItem`.
        let id: UUID
        let draft: Draft
        /// Sent during a turn, so it may belong to the next one.
        var queued: Bool
        /// Its images were read.
        var written = false
    }
    private var inFlight: [InFlight] = []
    var undelivered: [Draft] { inFlight.map(\.draft) }
    /// Keeps the order. A large image takes a while to read, and Claude to take it.
    @ObservationIgnored private let writer = DispatchQueue(label: "net.kalagar.agentpier.claude-input", qos: .userInitiated)

    @ObservationIgnored private let process = Process()
    @ObservationIgnored private let input = Pipe()
    @ObservationIgnored private var buffer = Data()
    @ObservationIgnored private var errorTail = ""
    /// A message was sent during the current turn, so another turn may follow.
    @ObservationIgnored private var queued = false
    @ObservationIgnored private var streamedMessages = Set<String>()
    @ObservationIgnored private let resuming: Bool
    @ObservationIgnored private let agent: AgentID
    @ObservationIgnored private let directory: String
    /// The agent's words when it could not resume the conversation.
    @ObservationIgnored private var resumeError: String?
    /// Output and errors; the reason for an end can be in either.
    @ObservationIgnored private var openPipes = 2
    @ObservationIgnored private var outputClosed = false

    init(agent: AgentID, directory: String, arguments: [String], permission: PermissionMode = .manual,
         prompt: Draft, tab: UUID, resuming id: String? = nil, forking fork: ForkPoint? = nil) throws {
        // Before a process starts, so that the message stays where it was typed.
        if let hint = Self.unsendable(prompt.text, agent: agent, directory: directory) { throw Refused(errorDescription: hint) }
        self.agent = agent
        self.directory = directory
        self.permission = permission
        sessionID = id
        resuming = id != nil || fork != nil
        let binary = ExecutableLocator.find("claude") ?? "claude"
        let command = agent.executablePrefix.dropLast() + [SessionLauncher.quote(binary)]
        let flags = ["-p", "--input-format", "stream-json", "--output-format", "stream-json",
                     "--verbose", "--include-partial-messages", "--prompt-suggestions", "true",
                     "--permission-prompts", "host", "--permission-prompt-tool", "stdio",
                     // The last one turns nothing on. Without it, Claude refuses a later change to Bypass permissions.
                     "--permission-mode", permission.rawValue, "--allow-dangerously-skip-permissions"]
        // The copy gets its own id, which Claude reports when it starts.
        let conversation = fork.map { ["--resume", $0.source, "--fork-session", "--resume-session-at", $0.at] }
            ?? id.map { ["--resume", $0] } ?? []
        let words = command + (flags + conversation + arguments).map(SessionLauncher.quote)

        // A login shell, so hooks and tools see the same PATH as in a terminal.
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", "exec " + words.joined(separator: " ")]
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        // For a changes tab. By default, only Auto mode tells what a command changed.
        process.environment = ["CLAUDE_CODE_BASH_EDIT_DIFF": "1"].merging(ProcessInfo.processInfo.environment) { $1 }

        let output = Pipe(), errors = Pipe()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = errors
        // Writing to a process that already exited must not kill the app.
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)

        // The main queue is FIFO, so chunks and the final EOF stay in order.
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.receive(data) } }
        }
        errors.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil }
            let text = String(decoding: data, as: UTF8.self)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if data.isEmpty { return self.pipeClosed() }
                    self.errorTail = String((self.errorTail + text).suffix(2000))
                }
            }
        }

        do {
            try AgentRecords.run(process, tab: tab)
            write(["type": "control_request", "request_id": UUID().uuidString,
                   "request": ["subtype": "initialize", "sdkMcpServers": [OpenChat.server]]])
            send(prompt)
        } catch {
            ended = true
            let item = ChatItem(kind: .user, text: prompt.text)
            items.append(item)
            inFlight.append(InFlight(id: item.id, draft: prompt, queued: false))
            let reason = "Could not start Claude: \(error.localizedDescription)"
            // Later, when somebody listens.
            DispatchQueue.main.async { MainActor.assumeIsolated { self.returnAll(reason, notStarted: true) } }
        }
    }

    @discardableResult
    func send(_ draft: Draft) -> Bool {
        guard !draft.isEmpty, !ended, !outputClosed else { return false }
        if let hint = Self.unsendable(draft.text, agent: agent, directory: directory) {
            notice(hint)
            return false
        }
        let item = ChatItem(kind: .user, text: draft.text.trimmingCharacters(in: .whitespacesAndNewlines), attachments: draft.attachments.map(\.name))
        items.append(item)
        if !draft.attachments.isEmpty || Self.commandName(in: draft.text) != nil { inFlight.append(InFlight(id: item.id, draft: draft, queued: turn.busy)) }
        queued = turn.busy
        turn.busy = true
        let text = draft.message, images = draft.images
        if images.isEmpty {
            write(["type": "user", "message": ["role": "user", "content": text]])
            wrote(item.id, nil)
            return true
        }
        writer.async { [weak self, input] in
            var issue: String?
            do {
                let content = (text.isEmpty ? [] : [["type": "text", "text": text]]) + (try images.map { try $0.claudeBlock() })
                Self.write(["type": "user", "message": ["role": "user", "content": content]], to: input)
            } catch { issue = error.localizedDescription }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.wrote(item.id, issue) } }
        }
        return true
    }

    /// `issue`: an image could not be read any more, so nothing was sent.
    private func wrote(_ id: UUID, _ issue: String?) {
        guard let index = inFlight.firstIndex(where: { $0.id == id }) else { return }
        inFlight[index].written = true
        guard let issue, !ended else { return }
        let alone = !inFlight[index].queued
        giveBack { $0.id == id }
        notice(issue)
        if alone { turn.stopped = true; turn.busy = false }
    }

    /// Moves messages from the chat back to the message box.
    private func giveBack(_ which: (InFlight) -> Bool) {
        let back = inFlight.filter(which)
        guard !back.isEmpty else { return }
        inFlight.removeAll(where: which)
        items.removeAll { item in back.contains { $0.id == item.id } }
        onReturned?(back.map(\.draft), answered)
    }

    /// Claude answered a command itself, to say that it cannot run it here.
    private func takeBackRefused(_ result: String) {
        guard let name = Self.refusedCommand(in: result) else { return }
        if items.last?.text != result { notice(result) }
        if Self.terminalOnly.contains(name) {
            notice(Self.terminalHint(name))
        } else if SuggestionCatalog.known(agent: agent, directory: directory, inLauncher: false)?.contains(where: { $0.name == "/" + name }) == true {
            // Listed for the folder, but not in the session that is running.
            notice("/\(name) may need a new chat. This one stays open.")
        }
        giveBack { !$0.queued && Self.commandName(in: $0.draft.text) == name }
    }

    /// The turn ended. A message sent meanwhile opens the next turn at once, or
    /// was already part of this one and failed with it.
    private func settleInFlight(failed: Bool) {
        let failed = failed && !turn.stopped
        if failed { giveBack { !$0.queued } }
        inFlight.removeAll { !$0.queued && $0.written }
        guard !inFlight.isEmpty else { return }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard let self, !turn.busy, !ended else { return }
            if failed { giveBack(\.written) } else { inFlight.removeAll(where: \.written) }
        }
    }

    func interrupt() {
        if busy { turn.stopped = true }
        write(["type": "control_request", "request_id": UUID().uuidString,
               "request": ["subtype": "interrupt"]])
    }

    func setPermission(_ mode: PermissionMode) {
        guard !ended, mode != permission || !permissionRequests.isEmpty else { return }
        let id = UUID().uuidString
        permissionRequests.insert(id)
        write(["type": "control_request", "request_id": id,
               "request": ["subtype": "set_permission_mode", "mode": mode.rawValue]])
    }

    func stop() {
        if process.isRunning { process.terminate() }
    }

    /// Still takes requests.
    var running: Bool { !ended && !outputClosed }

    /// Claude answers beside its work, and the conversation does not get it.
    func askAside(_ question: String, _ past: [SideChat.Past]) async throws -> String {
        let id = UUID().uuidString
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { answer in
                guard running else { return answer.resume(throwing: ProcessError.failed("Claude stopped before it answered.")) }
                asides[id] = answer
                write(["type": "control_request", "request_id": id, "request": ConversationCopy.claudeRequest(question, past)])
            }
        } onCancel: {
            Task { @MainActor in
                guard let answer = self.asides.removeValue(forKey: id) else { return }
                self.write(["type": "control_cancel_request", "request_id": id])
                answer.resume(throwing: CancellationError())
            }
        }
    }

    var mcpReady: Bool { running }
    var mcpThread: String? { nil }

    func mcp(_ method: String, _ params: [String: Any]) async throws -> [String: Any] {
        let id = UUID().uuidString
        return try await withCheckedThrowingContinuation { answer in
            guard running else { return answer.resume(throwing: ProcessError.failed("Claude stopped before it answered.")) }
            mcpCalls[id] = answer
            write(["type": "control_request", "request_id": id, "request": params.merging(["subtype": method]) { $1 }])
            Task { [weak self] in
                try? await Task.sleep(for: McpList.timeout)
                self?.mcpCalls.removeValue(forKey: id)?.resume(throwing: ProcessError.timedOut("Claude"))
            }
        }
    }

    func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {
        if request.toolName == OpenChat.card { return openChat(request) }
        var updated = request.input
        if let answers { updated["answers"] = answers }
        var response: [String: Any] = ["behavior": "allow", "updatedInput": updated]
        if always { response["updatedPermissions"] = request.suggestions }
        respond(request, response)
    }

    func deny(_ request: ApprovalRequest) {
        if request.toolName == OpenChat.card {
            approvals.removeAll { $0.id == request.id }
            guard let call = openCalls.removeValue(forKey: request.id) else { return }
            return toolReply(request.id, call, OpenChat.declined, failed: true)
        }
        respond(request, ["behavior": "deny", "message": "The user denied this action."])
    }

    private func respond(_ request: ApprovalRequest, _ response: [String: Any]) {
        approvals.removeAll { $0.id == request.id }
        answer(request.id, response)
    }

    private func answer(_ id: String, _ response: [String: Any]) {
        write(["type": "control_response",
               "response": ["subtype": "success", "request_id": id, "response": response]])
    }

    private func openChat(_ request: ApprovalRequest) {
        approvals.removeAll { $0.id == request.id }
        guard let call = openCalls.removeValue(forKey: request.id), let message = request.input["message"] as? String else { return }
        let open = onOpenChat
        Task {
            let problem = if let open { await open(message) } else { OpenChat.unavailable as String? }
            toolReply(request.id, call, problem ?? OpenChat.opened, failed: problem != nil)
        }
    }

    /// Claude speaks MCP with the app's own server through control requests.
    private func serve(_ id: String, _ message: [String: Any]) {
        let call = message["id"] ?? 0
        let params = message["params"] as? [String: Any] ?? [:]
        switch message["method"] as? String {
        case "initialize":
            mcpReply(id, call, ["protocolVersion": params["protocolVersion"] ?? "2025-06-18",
                                "capabilities": ["tools": [String: Any]()],
                                "serverInfo": ["name": OpenChat.server, "version": "1.0"]])
        case "tools/list":
            // Loaded at once, so that Claude need not search for it first.
            mcpReply(id, call, ["tools": [["name": OpenChat.tool, "description": OpenChat.description,
                                           "inputSchema": OpenChat.schema, "_meta": ["anthropic/alwaysLoad": true]],
                                          ["name": SendToOther.tool, "description": SendToOther.description,
                                           "inputSchema": SendToOther.schema, "_meta": ["anthropic/alwaysLoad": true]]] + AgentBrowser.tools])
        case "tools/call":
            // Claude Code asked before this call, if the chat's permission choice says so.
            if let action = AgentBrowser.Action(tool: params["name"] as? String ?? "", arguments: params["arguments"]) {
                let use = onBrowser
                Task {
                    let found = if let use { await use(action) } else { AgentBrowser.unavailable }
                    mcpReply(id, call, ["content": found.content, "isError": found.failed])
                }
                return
            }
            if params["name"] as? String == SendToOther.tool {
                guard let text = OpenChat.message(params["arguments"]) else {
                    return toolReply(id, call, "A message is needed.", failed: true)
                }
                let problem = if let onSendToOther { onSendToOther(text) } else { SendToOther.unavailable as String? }
                return toolReply(id, call, problem ?? SendToOther.sent, failed: problem != nil)
            }
            guard params["name"] as? String == OpenChat.tool, let text = OpenChat.message(params["arguments"]) else {
                return toolReply(id, call, "A message is needed.", failed: true)
            }
            openCalls[id] = call
            approvals.append(OpenChat.request(id: id, message: text))
        default: // Notifications and pings.
            mcpReply(id, call, [:])
        }
    }

    private func toolReply(_ id: String, _ call: Any, _ text: String, failed: Bool) {
        mcpReply(id, call, ["content": [["type": "text", "text": text]], "isError": failed])
    }

    private func mcpReply(_ id: String, _ call: Any, _ result: [String: Any]) {
        answer(id, ["mcp_response": ["jsonrpc": "2.0", "id": call, "result": result]])
    }

    private func write(_ object: [String: Any]) {
        writer.async { [input] in Self.write(object, to: input) }
    }

    private nonisolated static func write(_ object: [String: Any], to input: Pipe) {
        guard var data = try? JSONSerialization.data(withJSONObject: object) else { return }
        data.append(0x0A)
        try? input.fileHandleForWriting.write(contentsOf: data)
    }

    private func notice(_ text: String) {
        items.append(ChatItem(kind: .notice, text: text))
    }

    private func receive(_ data: Data) {
        if data.isEmpty {
            outputClosed = true
            asides.values.forEach { $0.resume(throwing: ProcessError.failed("Claude stopped before it answered.")) }
            asides = [:]
            mcpCalls.values.forEach { $0.resume(throwing: ProcessError.failed("Claude stopped before it answered.")) }
            mcpCalls = [:]
            onSuggestion?(nil)
            pipeClosed()
            // A child process can keep the errors open after the agent ended.
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(2))
                self?.finish()
            }
            return
        }
        buffer.append(data)
        while let newline = buffer.firstIndex(of: 0x0A) {
            let line = buffer[buffer.startIndex..<newline]
            if let message = try? JSONSerialization.jsonObject(with: line) as? [String: Any] {
                handle(message)
            }
            buffer.removeSubrange(buffer.startIndex...newline)
        }
    }

    private func pipeClosed() {
        openPipes -= 1
        if openPipes == 0 { finish() }
    }

    private func finish(checks: Int = 0) {
        guard !ended else { return }
        // The output can close a moment before the process is gone.
        if !answered, process.isRunning, checks < 20 {
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(50))
                self?.finish(checks: checks + 1)
            }
            return
        }
        ended = true
        // The shell's code for a program that is not there.
        if !answered, process.processIdentifier > 0, !process.isRunning, process.terminationStatus == 127 {
            let detail = errorTail.trimmingCharacters(in: .whitespacesAndNewlines)
            return returnAll(detail.isEmpty ? "Claude could not be started." : detail, notStarted: true)
        }
        if resuming, !answered, let reason = resumeError ?? ResumeFailure.reason(in: errorTail) {
            return returnAll(reason)
        }
        turn.busy = false
        approvals = []
        items.stopTools()
        let detail = errorTail.trimmingCharacters(in: .whitespacesAndNewlines)
        notice(detail.isEmpty ? "Session ended." : "Session ended.\n\(detail)")
        items[items.count - 1].failedStart = !answered && !opened
    }

    /// No message reached the conversation.
    private func returnAll(_ reason: String, notStarted: Bool = false) {
        turn.stopped = true
        turn.busy = false
        approvals = []
        let unsent = items.filter { $0.kind == .user }.map(\.text).filter { !$0.isEmpty }
        let attachments = inFlight.flatMap(\.draft.attachments)
        inFlight = []
        items.removeAll { $0.kind == .user }
        onResumeFailed?(ResumeFailure(reason: reason, unsent: unsent.joined(separator: "\n\n"), attachments: attachments, notStarted: notStarted))
    }

    /// Shared by the live stream and saved transcripts.
    nonisolated static func appendAssistant(_ body: [String: Any]?, text includeText: Bool, to items: inout [ChatItem]) {
        for block in body?["content"] as? [[String: Any]] ?? [] {
            if block["type"] as? String == "tool_use" {
                var item = ChatItem(kind: .tool, text: "")
                item.toolID = block["id"] as? String
                item.toolName = block["name"] as? String ?? "Tool"
                item.input = block["input"] as? [String: Any] ?? [:]
                item.activity = .tool(item.toolName, item.input)
                items.append(item)
            } else if includeText, let text = block["text"] as? String {
                items.append(ChatItem(kind: .assistant, text: text))
            }
        }
    }

    /// What Claude Code notes beside the body of a message. It has another name in
    /// a saved conversation than in the stream, and belongs to the only result.
    nonisolated static func resultDetails(_ message: [String: Any]) -> [String: Any]? {
        let blocks = (message["message"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
        guard blocks.count(where: { $0["type"] as? String == "tool_result" }) == 1 else { return nil }
        return (message["tool_use_result"] ?? message["toolUseResult"]) as? [String: Any]
    }

    /// Takes the whole message, for its `resultDetails`.
    nonisolated static func applyToolResults(_ message: [String: Any], to items: inout [ChatItem]) {
        let blocks = (message["message"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
        let one = blocks.count { $0["type"] as? String == "tool_result" } == 1
        let details = resultDetails(message)
        let ends = message["tool_result_meta"] as? [[String: Any]] ?? []
        for block in blocks {
            guard block["type"] as? String == "tool_result",
                  let id = block["tool_use_id"] as? String,
                  let index = items.lastIndex(where: { $0.toolID == id }) else { continue }
            if let text = block["content"] as? String {
                items[index].output = text
            } else {
                let parts = block["content"] as? [[String: Any]] ?? []
                items[index].output = parts.compactMap { $0["text"] as? String }.joined(separator: "\n")
            }
            // "stopped_during_run", for example, or "end_unknown" after a crash. The
            // text is written for the model.
            let end = (ends.first { $0["id"] as? String == id }?["call_ended"] ?? (one ? message["toolCallEnded"] : nil)) as? String
            if end?.hasPrefix("stopped") == true || end == "end_unknown" || details?["interrupted"] as? Bool == true {
                items[index].state = .stopped
                if items[index].activity != nil, end != nil { items[index].output = nil }
                continue
            }
            var failed = block["is_error"] as? Bool ?? false
            if case .command = items[index].activity, items[index].toolName.hasSuffix("ctx_shell"),
               ToolActivity.saysFailed(items[index].output ?? "") { failed = true }
            items[index].state = failed ? .failed : .done
            if failed, items[index].activity != nil {
                items[index].output = items[index].output?.replacing(#/^<tool_use_error>|<\/tool_use_error>$/#, with: "")
            } else if case .edits(var edits) = items[index].activity, let details {
                edits[0].diff = FileEdit.claudeDiff(details)
                edits[0].created = details["type"] as? String == "create"
                items[index].activity = .edits(edits)
            }
        }
    }

    private func handle(_ message: [String: Any]) {
        // Subagent traffic stays inside its parent's tool card, except for its edits in a changes tab.
        let nested = message["parent_tool_use_id"] is String
        let body = message["message"] as? [String: Any]
        editLog.add(claude: message, nested: nested)
        if editLog.edits.count != edits.count { edits = editLog.edits }

        if message["type"] as? String == "system", !nested, let mode = message["permissionMode"] as? String {
            permission = PermissionMode(reported: mode)
        }

        switch message["type"] as? String {
        case "system" where message["subtype"] as? String == "init":
            sessionID = message["session_id"] as? String ?? sessionID
            opened = true
            if !turn.busy { queued = false }
            // A later command gets a turn of its own.
            for index in inFlight.indices where index == 0 || Self.commandName(in: inFlight[index].draft.text) == nil {
                inFlight[index].queued = false
            }
            onSuggestion?(nil)
            turn.busy = true // Opens every turn; a queued one follows a `result` at once.

        case "stream_event" where !nested:
            guard let event = message["event"] as? [String: Any] else { return }
            if event["type"] as? String == "message_start",
               let id = (event["message"] as? [String: Any])?["id"] as? String {
                streamedMessages.insert(id)
                turn.busy = true
                if !answered { answered = true }
                inFlight.removeAll { !$0.queued && $0.written }
            } else if event["type"] as? String == "content_block_start",
                      (event["content_block"] as? [String: Any])?["type"] as? String == "text" {
                items.append(ChatItem(kind: .assistant, text: ""))
            } else if let delta = event["delta"] as? [String: Any], let text = delta["text"] as? String,
                      let last = items.lastIndex(where: { $0.kind == .assistant }) { // A notice may follow it.
                items[last].text += text
            }

        case "assistant" where !nested:
            // Local commands such as /cost reply without streaming first.
            let streamed = (body?["id"] as? String).map(streamedMessages.contains) ?? false
            Self.appendAssistant(body, text: !streamed, to: &items)
            if !answered { answered = true }

        case "user" where !nested:
            Self.applyToolResults(message, to: &items)

        case "control_request":
            guard let id = message["request_id"] as? String,
                  let request = message["request"] as? [String: Any] else { return }
            if request["subtype"] as? String == "mcp_message", request["server_name"] as? String == OpenChat.server {
                return serve(id, request["message"] as? [String: Any] ?? [:])
            }
            guard request["subtype"] as? String == "can_use_tool" else { return }
            // The card for a new chat comes with the call itself, in every mode.
            if [OpenChat.tool, SendToOther.tool].map({ "mcp__\(OpenChat.server)__\($0)" }).contains(request["tool_name"] as? String),
               (request["mcp_server"] as? [String: Any])?["source"] as? String == "sdk" {
                return answer(id, ["behavior": "allow", "updatedInput": request["input"] ?? [String: Any]()])
            }
            var card = ApprovalRequest(id: id,
                                       toolName: request["tool_name"] as? String ?? "Tool",
                                       input: request["input"] as? [String: Any] ?? [:],
                                       suggestions: request["permission_suggestions"] as? [Any] ?? [])
            if (request["mcp_server"] as? [String: Any])?["source"] as? String == "sdk",
               card.toolName.hasPrefix("mcp__\(OpenChat.server)__"),
               let question = AgentBrowser.question(String(card.toolName.dropFirst("mcp__\(OpenChat.server)__".count)), agent: "Claude") {
                card.title = question
                if let detail = AgentBrowser.detail(card.input, element: { browserElement?($0) }) {
                    (card.blocks, card.reason) = ([.init(text: detail)], "")
                }
            }
            approvals.append(card)

        case "control_response":
            guard let reply = message["response"] as? [String: Any] else { return }
            if let id = reply["request_id"] as? String, let answer = asides.removeValue(forKey: id) {
                return answer.resume(with: ConversationCopy.claudeAnswer(reply))
            }
            if let id = reply["request_id"] as? String, let answer = mcpCalls.removeValue(forKey: id) {
                if reply["subtype"] as? String == "error" {
                    return answer.resume(throwing: ProcessError.failed(reply["error"] as? String ?? "Claude gave no reason."))
                }
                return answer.resume(returning: reply["response"] as? [String: Any] ?? [:])
            }
            let details = reply["response"] as? [String: Any]
            if let id = reply["request_id"] as? String, id == contextRequest {
                contextRequest = nil
                contextUsed = (details?["percentage"] as? NSNumber).map { min(100, max(0, $0.intValue)) }
                return
            }
            if let details { KeySources.shared.note(details, agent: agent, directory: directory) }
            if let mode = details?["current_permission_mode"] as? String { // Of `initialize`.
                permission = PermissionMode(reported: mode)
            }
            guard let id = reply["request_id"] as? String, permissionRequests.remove(id) != nil else { return }
            if reply["subtype"] as? String == "error" {
                notice("The permissions did not change. \(reply["error"] as? String ?? "Claude gave no reason.")")
            } else if let mode = details?["mode"] as? String {
                permission = PermissionMode(reported: mode)
            }

        case "control_cancel_request":
            approvals.removeAll { $0.id == message["request_id"] as? String }

        case "result":
            let failed = message["is_error"] as? Bool == true
            let errors = (message["errors"] as? [String] ?? []).joined(separator: "\n")
            if failed, resuming, !answered, let reason = ResumeFailure.reason(in: errors) {
                resumeError = reason // The process ends now; `finish` reports it.
                return
            }
            // No model ran, so this is Claude's own answer.
            if !failed, message["num_turns"] as? Int == 0, let result = message["result"] as? String { takeBackRefused(result) }
            settleInFlight(failed: failed)
            items.stopTools()
            if !failed, !turn.stopped { items.addTime(milliseconds: message["duration_ms"] as? Int) }
            turn.busy = false
            approvals = []
            // Claude answers this itself; nothing goes to a model.
            let id = UUID().uuidString
            contextRequest = id
            write(["type": "control_request", "request_id": id, "request": ["subtype": "get_context_usage", "detail": "summary"]])
            if failed {
                notice(message["result"] as? String ?? (errors.isEmpty ? "The turn stopped before finishing." : errors))
            }

        case "prompt_suggestion":
            // One that comes after the next message was sent is too late.
            guard !turn.busy, !queued, !ended,
                  let text = (message["suggestion"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else { return }
            onSuggestion?(text)

        default:
            break
        }
    }
}
