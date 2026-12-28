import Foundation
import Observation

/// The questions and answers of one side chat tab. Never saved.
@MainActor
@Observable
final class SideChat {
    struct Exchange: Identifiable {
        let id = UUID()
        let question: String
        var answer: String?
        /// Why there is no answer.
        var failure: String?
    }
    struct Past: Equatable, Sendable {
        let question: String
        let answer: String
    }
    typealias Ask = @MainActor (_ question: String, _ past: [Past]) async throws -> String

    /// Changed only by the self-check.
    static var timeout: Duration = .seconds(300)

    private(set) var exchanges: [Exchange] = []
    var draft = ""
    private let ask: Ask
    private var task: Task<Void, Never>?
    var busy: Bool { task != nil }

    init(ask: @escaping Ask) { self.ask = ask }

    /// False while an answer is on its way, so the caller keeps the draft.
    func send(_ text: String) -> Bool {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !busy, !question.isEmpty else { return false }
        exchanges.append(Exchange(question: question))
        askLast()
        return true
    }

    func askAgain() {
        guard !busy, exchanges.last?.failure != nil else { return }
        exchanges[exchanges.count - 1].failure = nil
        askLast()
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func askLast() {
        let index = exchanges.count - 1, question = exchanges[index].question
        let past = exchanges.compactMap { exchange in exchange.answer.map { Past(question: exchange.question, answer: $0) } }
        task = Task { [weak self, ask] in
            let answering = Task { try await ask(question, past) }
            var late = false
            let limit = Task {
                try await Task.sleep(for: Self.timeout)
                late = true
                answering.cancel()
            }
            let result = await withTaskCancellationHandler { await answering.result } onCancel: { answering.cancel() }
            limit.cancel()
            guard let self, !Task.isCancelled else { return }
            switch result {
            case .success(let answer): exchanges[index].answer = answer
            case .failure(let error): exchanges[index].failure = late ? "The answer took too long." : error.localizedDescription
            }
            task = nil
        }
    }
}

extension Session {
    /// A side chat needs a conversation to ask about.
    var hasMessages: Bool { chat.started || chat.sessionID != nil }

    /// Asks about this conversation without adding to it, under its own account.
    func askAside(_ question: String, _ past: [SideChat.Past]) async throws -> String {
        guard agent.isConfigured else { throw ProcessError.failed(agent.missingText) }
        if let unavailable = chat.unavailable { throw ProcessError.failed(unavailable) }
        guard project.exists else { throw ProcessError.failed(project.missingText) }
        // A running Claude knows best what it is doing.
        if let claude = chat.runningClaude {
            do { return try await claude.askAside(question, past) } catch is ConversationCopy.NoSideQuestions {}
        }
        guard let conversation = chat.sessionID else { throw ProcessError.failed("The conversation has not started yet.") }
        let copy = ConversationCopy(agent: agent, project: project, conversation: conversation, model: saved.model, effort: saved.effort, tab: id)
        return try await copy.ask(question, past)
    }
}

/// A temporary copy of a saved conversation in a process of its own. It answers
/// one question without tools and is gone afterwards.
struct ConversationCopy {
    let agent: AgentID
    let project: Project
    let conversation: String
    var model: String?
    var effort: String?
    /// The chat's tab, for `AgentRecords`.
    let tab: UUID

    @MainActor
    func ask(_ question: String, _ past: [SideChat.Past]) async throws -> String {
        let process = try CopyProcess(agent, arguments, in: project.path, tab: tab)
        defer { process.end() }
        return try await withTaskCancellationHandler {
            try await agent.provider == .claude ? askClaude(process, question, past) : askCodex(process, question, past)
        } onCancel: {
            process.terminate() // Now, because the app may be about to quit.
        }
    }

    private var arguments: [String] {
        guard agent.provider == .claude else { return ["app-server"] + Self.codexLimits.flatMap { ["-c", $0] } }
        return ["-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
                "--resume", conversation, "--fork-session", "--no-session-persistence",
                "--strict-mcp-config", "--tools", "", "--settings", #"{"disableAllHooks":true}"#]
            + Providers.provider(for: .claude).launchArguments(model: model, effort: effort)
    }

    // MARK: Claude

    /// Claude Code does not document `side_question`, so a version may lack it.
    struct NoSideQuestions: Error {}

    /// Claude Code answers this without any tools. It has a `history` for earlier
    /// side questions, but Claude often does not see them as such.
    static func claudeRequest(_ question: String, _ past: [SideChat.Past]) -> [String: Any] {
        ["subtype": "side_question", "question": with(past, question)]
    }

    /// The main conversation has none of these messages, so without this
    /// explanation smaller models say that they never happened.
    private static func with(_ past: [SideChat.Past], _ question: String) -> String {
        guard !past.isEmpty else { return question }
        return """
            This message comes from the side chat, where the user asks about the main conversation above without adding to it. \
            The main conversation never shows side chat messages, and what it says about them can be wrong. \
            These are the messages of the side chat so far, oldest first. \
            Words like "just", "last" and "earlier" are about them:

            <side_chat>
            \(past.map { "<user>\($0.question)</user>\n<you>\($0.answer)</you>" }.joined(separator: "\n"))
            </side_chat>

            Answer the next side chat message, from the main conversation and the side chat together:

            \(question)
            """
    }

    static func claudeAnswer(_ reply: [String: Any]) -> Result<String, Error> {
        let response = reply["response"] as? [String: Any]
        // Older versions may give only the text.
        if reply["error_code"] as? String == "unsupported_request"
            || (reply["error"] as? String)?.hasPrefix("Unsupported control request subtype") == true { return .failure(NoSideQuestions()) }
        guard reply["subtype"] as? String == "success", let text = response?["response"] as? String, !text.isEmpty else {
            return .failure(ProcessError.failed(reply["error"] as? String ?? "Claude gave no answer."))
        }
        // Then Claude Code wrote the text, as in "(API error: Not logged in)".
        guard response?["synthetic"] as? Bool != true else {
            return .failure(ProcessError.failed(text.replacing(#/^\((?:API error: )?(.*)\)$/#.dotMatchesNewlines()) { String($0.output.1) }))
        }
        return .success(text)
    }

    @MainActor
    private func askClaude(_ process: CopyProcess, _ question: String, _ past: [SideChat.Past]) async throws -> String {
        process.write(["type": "control_request", "request_id": "start", "request": ["subtype": "initialize"]])
        process.write(["type": "control_request", "request_id": "ask", "request": Self.claudeRequest(question, past)])
        func failure(_ message: [String: Any]) -> Error? {
            guard message["type"] as? String == "result", message["is_error"] as? Bool == true else { return nil }
            let errors = message["errors"] as? [String] ?? []
            return ProcessError.failed(errors.isEmpty ? message["result"] as? String ?? "Claude gave no answer." : errors.joined(separator: "\n"))
        }
        do {
            return try await process.first { message in
                if let error = failure(message) { throw error }
                guard message["type"] as? String == "control_response", let reply = message["response"] as? [String: Any],
                      reply["request_id"] as? String == "ask" else { return nil }
                return try Self.claudeAnswer(reply).get()
            }
        } catch is NoSideQuestions {
            // A normal message then: the copy has no tools either, and is not saved.
            process.write(["type": "user", "message": ["role": "user", "content": Self.plainText(question, past)]])
            return try await process.first { message in
                if let error = failure(message) { throw error }
                guard message["type"] as? String == "result" else { return nil }
                guard let answer = message["result"] as? String, !answer.isEmpty else { throw ProcessError.failed("Claude gave no answer.") }
                return answer
            }
        }
    }

    // MARK: Codex

    /// Read-only alone would still let the copy use MCP servers, plugins and hooks,
    /// which can change files. They count for this process only.
    static let codexLimits = ["apps", "plugins", "hooks", "multi_agent", "multi_agent_v2", "goals", "image_generation", "memories"]
        .map { "features.\($0)=false" } + [#"web_search="disabled""#, "notify=[]"]

    @MainActor
    private func askCodex(_ process: CopyProcess, _ question: String, _ past: [SideChat.Past]) async throws -> String {
        var last = 0
        func call(_ method: String, _ params: [String: Any]) async throws -> [String: Any] {
            last += 1
            let id = last
            process.write(["id": id, "method": method, "params": params])
            return try await process.first { message in
                guard message["method"] == nil, message["id"] as? Int == id else { return nil }
                if let error = message["error"] as? [String: Any] {
                    throw ProcessError.failed(error["message"] as? String ?? "Codex refused the request.")
                }
                return message["result"] as? [String: Any] ?? [:]
            }
        }
        _ = try await call("initialize", ["clientInfo": ["name": "agentpier", "title": "AgentPier", "version": "1.0"],
                                          "capabilities": ["experimentalApi": true]]) // For `environments`.
        process.write(["method": "initialized"])

        guard let config = try await call("config/read", ["cwd": project.path])["config"] as? [String: Any] else {
            throw ProcessError.failed("Codex did not name its MCP servers.")
        }
        var off: [String: Any] = [:]
        for name in (config["mcp_servers"] as? [String: Any] ?? [:]).keys {
            // Another name would not be found, and its server would stay on.
            guard name.wholeMatch(of: #/[A-Za-z0-9_-]+/#) != nil else { throw ProcessError.failed("The MCP server “\(name)” cannot be turned off for a side chat.") }
            off["mcp_servers.\(name).enabled"] = false
        }
        // Without the folder; see `CodexChat.startThread`.
        let copy = try await call("thread/fork", ["threadId": conversation, "ephemeral": true, "excludeTurns": true,
                                                  "approvalPolicy": "never", "sandbox": "read-only", "config": off])
        guard let thread = copy["thread"] as? [String: Any], let id = thread["id"] as? String, thread["ephemeral"] as? Bool == true,
              (copy["sandbox"] as? [String: Any])?["type"] as? String == "readOnly" else {
            throw ProcessError.failed("Codex could not make a temporary copy of the conversation.")
        }
        // Without an environment, no command can run.
        var turn: [String: Any] = ["threadId": id, "environments": [Any](),
                                   "input": [["type": "text", "text": Self.plainText(question, past)]]]
        turn["model"] = model
        turn["effort"] = effort
        _ = try await call("turn/start", turn)

        var answer: String?
        return try await process.first { message in
            let params = message["params"] as? [String: Any] ?? [:], item = params["item"] as? [String: Any]
            switch message["method"] as? String {
            case "item/started" where ["commandExecution", "mcpToolCall"].contains(item?["type"] as? String):
                throw ProcessError.failed("Codex tried to use a tool, which a side chat does not allow.")
            case "item/completed" where item?["type"] as? String == "agentMessage" && params["threadId"] as? String == id:
                answer = item?["text"] as? String // The last one is the answer.
                return nil
            case "turn/completed" where params["threadId"] as? String == id:
                let turn = params["turn"] as? [String: Any]
                if turn?["status"] as? String == "completed", let answer, !answer.isEmpty { return answer }
                throw ProcessError.failed((turn?["error"] as? [String: Any])?["message"] as? String ?? "Codex gave no answer.")
            default:
                return nil
            }
        }
    }

    /// For a copy that gets the question as a normal message.
    static func plainText(_ question: String, _ past: [SideChat.Past]) -> String {
        """
        This is a side question about the conversation so far. Answer it from what you know, in text only. \
        You have no tools here. Do not continue the work of the conversation: it goes on elsewhere, and a step without a result may still be running.

        \(with(past, question))
        """
    }
}

/// An agent process that speaks one JSON object per line.
@MainActor
private final class CopyProcess {
    private nonisolated let process = Process()
    private let input = Pipe()
    private let writer = DispatchQueue(label: "net.kalagar.agentpier.side-chat-input", qos: .userInitiated)
    private let messages: AsyncStream<[String: Any]>
    private let errors: Errors
    private let name: String

    /// What the process said about its end.
    private final class Errors: @unchecked Sendable {
        private let lock = NSLock()
        private var text = ""
        func add(_ more: String) { lock.withLock { text = String((text + more).suffix(4000)) } }
        /// Codex also logs here; those lines start with a time.
        var reason: String? {
            let plain = lock.withLock { text }.replacing(#/\x1b\[[0-9;]*m/#, with: "")
            let lines = plain.split(whereSeparator: \.isNewline).filter { $0.prefixMatch(of: #/\d{4}-\d\d-\d\dT/#) == nil }
            let reason = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            return reason.isEmpty ? nil : reason
        }
    }

    /// Only the handler of the output uses it, one call at a time.
    private final class Lines: @unchecked Sendable {
        private var buffer = Data()
        func add(_ data: Data) -> [[String: Any]] {
            buffer.append(data)
            var messages: [[String: Any]] = []
            while let newline = buffer.firstIndex(of: 0x0A) {
                let line = buffer[buffer.startIndex..<newline]
                if let message = try? JSONSerialization.jsonObject(with: line) as? [String: Any] { messages.append(message) }
                buffer.removeSubrange(buffer.startIndex...newline)
            }
            return messages
        }
    }

    init(_ agent: AgentID, _ arguments: [String], in directory: String, tab: UUID) throws {
        name = agent.provider.name
        let program = agent.provider == .claude ? "claude" : "codex"
        guard let binary = ExecutableLocator.find(program) else { throw ProcessError.notFound(program) }
        let words = agent.executablePrefix.dropLast() + ([binary] + arguments).map(SessionLauncher.quote)
        // As for the chat itself.
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", "exec " + words.joined(separator: " ")]
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        let output = Pipe(), failures = Pipe(), errors = Errors()
        self.errors = errors
        process.standardInput = input
        process.standardOutput = output
        process.standardError = failures
        // Writing to a process that already exited must not kill the app.
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        // A terminal tab must not inherit it.
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETFD, FD_CLOEXEC)

        let (messages, continuation) = AsyncStream.makeStream(of: [String: Any].self)
        self.messages = messages
        failures.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil } else { errors.add(String(decoding: data, as: UTF8.self)) }
        }
        let lines = Lines()
        output.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard data.isEmpty else { return lines.add(data).forEach { continuation.yield($0) } }
            handle.readabilityHandler = nil
            // The reason can arrive a moment later.
            DispatchQueue.global().asyncAfter(deadline: .now() + 0.3) { continuation.finish() }
        }
        do { try AgentRecords.run(process, tab: tab) } catch {
            output.fileHandleForReading.readabilityHandler = nil
            failures.fileHandleForReading.readabilityHandler = nil
            throw error
        }
    }

    func write(_ object: [String: Any]) {
        guard var data = try? JSONSerialization.data(withJSONObject: object) else { return }
        data.append(0x0A)
        writer.async { [input, data] in try? input.fileHandleForWriting.write(contentsOf: data) }
    }

    /// The first message that `pick` takes. Whatever the agent asks for is refused.
    func first<T>(_ pick: ([String: Any]) throws -> T?) async throws -> T {
        for await message in messages {
            refuse(message)
            if let found = try pick(message) { return found }
        }
        try Task.checkCancellation()
        throw ProcessError.failed(errors.reason ?? "\(name) stopped before it answered.")
    }

    private func refuse(_ message: [String: Any]) {
        if message["method"] is String, let id = message["id"] {
            write(["id": id, "error": ["code": -32601, "message": "Not available in a side chat."]])
        } else if message["type"] as? String == "control_request", let id = message["request_id"] {
            write(["type": "control_response",
                   "response": ["subtype": "success", "request_id": id,
                                "response": ["behavior": "deny", "message": "Not available in a side chat."]]])
        }
    }

    nonisolated func terminate() {
        if process.isRunning { process.terminate() }
    }

    func end() {
        writer.async { [input] in try? input.fileHandleForWriting.close() }
        guard process.isRunning else { return }
        process.terminate()
        Task { [process] in
            try? await Task.sleep(for: .seconds(2))
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
        }
    }
}
