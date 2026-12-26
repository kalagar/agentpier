import Foundation
import Observation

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
    /// False when the message was not accepted, so the caller keeps the draft.
    func send(_ text: String) -> Bool
    func interrupt()
    func stop()
    func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?)
    func deny(_ request: ApprovalRequest)
}

extension AgentChat {
    var busy: Bool { turn.busy }
}

/// Drives Codex through `codex exec --json`, one process per turn; follow-up
/// turns use `codex exec resume <thread>`. `exec` cannot ask for approval, so
/// commands run in the workspace-write sandbox (project folder only).
@MainActor
@Observable
final class CodexChat: AgentChat {
    /// Shown by the message field. Keep in step with the flags in `run`.
    static let permissionNote = "Codex edits files in this project and runs commands without asking."

    private(set) var items: [ChatItem] = []
    let approvals: [ApprovalRequest] = []
    private(set) var turn = TurnState()
    private(set) var ended = false
    private(set) var answered = false

    @ObservationIgnored private let agent: AgentID
    @ObservationIgnored private let directory: String
    @ObservationIgnored private let arguments: [String]
    private var threadID: String?
    var sessionID: String? { threadID }
    @ObservationIgnored private var process: Process?
    @ObservationIgnored private var buffer = Data()
    @ObservationIgnored private var errorTail = ""

    init(agent: AgentID, directory: String, arguments: [String], prompt: String, resuming id: String? = nil) {
        threadID = id
        self.agent = agent
        self.directory = directory
        self.arguments = arguments
        send(prompt)
    }

    @discardableResult
    func send(_ text: String) -> Bool {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !ended, !busy else { return false }
        items.append(ChatItem(kind: .user, text: text))
        turn.busy = true
        run(text)
        return true
    }

    func interrupt() {
        if busy { turn.stopped = true }
        process?.terminate()
    }

    func stop() {
        ended = true
        process?.terminate()
    }

    func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {}
    func deny(_ request: ApprovalRequest) {}

    private func run(_ text: String) {
        let binary = ExecutableLocator.find("codex") ?? "codex"
        let command = agent.executablePrefix.dropLast() + [SessionLauncher.quote(binary)]
        var flags = ["exec"] + (threadID != nil ? ["resume"] : [])
        flags += ["--json", "--skip-git-repo-check",
                  "-c", "approval_policy=\"never\"", "-c", "sandbox_mode=\"workspace-write\""]
        flags += arguments
        if let threadID { flags.append(threadID) }
        flags.append(text)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", "exec " + (command + flags.map(SessionLauncher.quote)).joined(separator: " ")]
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        let output = Pipe(), errors = Pipe()
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = errors
        buffer = Data()
        errorTail = ""

        output.fileHandleForReading.readabilityHandler = { [weak self, weak process] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    // A finished turn's process may close its output after the next turn began.
                    guard let self, process === self.process else { return }
                    self.receive(data)
                }
            }
        }
        errors.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil; return }
            let text = String(decoding: data, as: UTF8.self)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.errorTail = String((self.errorTail + text).suffix(1500))
                }
            }
        }
        self.process = process
        do { try process.run() } catch {
            turn.stopped = true
            turn.busy = false
            items.append(ChatItem(kind: .notice, text: "Could not start Codex: \(error.localizedDescription)"))
        }
    }

    private func receive(_ data: Data) {
        if data.isEmpty { return turnEnded() }
        buffer.append(data)
        while let newline = buffer.firstIndex(of: 0x0A) {
            let line = buffer[buffer.startIndex..<newline]
            if let event = try? JSONSerialization.jsonObject(with: line) as? [String: Any] { handle(event) }
            buffer.removeSubrange(buffer.startIndex...newline)
        }
    }

    /// The output closed. Still busy means that Codex never reported the end of the turn.
    private func turnEnded() {
        guard busy else { return }
        let byUser = turn.stopped
        turn.stopped = true
        turn.busy = false
        if byUser { return }
        let detail = errorTail.trimmingCharacters(in: .whitespacesAndNewlines)
        items.append(ChatItem(kind: .notice, text: detail.isEmpty ? "Codex stopped before finishing." : detail))
    }

    private func handle(_ event: [String: Any]) {
        switch event["type"] as? String {
        case "thread.started":
            threadID = event["thread_id"] as? String ?? threadID
        case "item.started", "item.completed":
            guard let item = event["item"] as? [String: Any], let id = item["id"] as? String else { return }
            apply(item, id: id, done: event["type"] as? String == "item.completed")
            // `error` items are config warnings from before the message is saved.
            if !answered, item["type"] as? String != "error" { answered = true }
        case "turn.completed":
            turn.busy = false
        case "turn.failed":
            turn.busy = false
            let message = (event["error"] as? [String: Any])?["message"] as? String
            items.append(ChatItem(kind: .notice, text: message ?? "The turn failed."))
        case "error":
            if let message = event["message"] as? String, !message.contains("Reconnecting") {
                items.append(ChatItem(kind: .notice, text: message))
            }
        default:
            break
        }
    }

    private func apply(_ item: [String: Any], id: String, done: Bool) {
        switch item["type"] as? String {
        case "agent_message":
            if done, let text = item["text"] as? String { items.append(ChatItem(kind: .assistant, text: text)) }
        case "command_execution":
            update(id, name: "Bash", input: ["command": item["command"] as? String ?? ""],
                   output: done ? item["aggregated_output"] as? String ?? "" : nil,
                   failed: done && (item["exit_code"] as? Int ?? 0) != 0)
        case "file_change":
            let changes = item["changes"] as? [[String: Any]] ?? []
            let paths = changes.compactMap { $0["path"] as? String }.joined(separator: ", ")
            let kinds = changes.map { "\($0["kind"] as? String ?? "update") \($0["path"] as? String ?? "")" }
            update(id, name: "Edit", input: ["file_path": paths],
                   output: done ? kinds.joined(separator: "\n") : nil, failed: item["status"] as? String == "failed")
        case "mcp_tool_call":
            let name = "\(item["server"] as? String ?? "mcp"):\(item["tool"] as? String ?? "tool")"
            update(id, name: name, input: item["arguments"] as? [String: Any] ?? [:],
                   output: done ? "" : nil, failed: item["status"] as? String == "failed")
        case "web_search":
            update(id, name: "Search", input: ["query": item["query"] as? String ?? ""], output: done ? "" : nil, failed: false)
        default:
            break  // reasoning, todo lists and config warnings stay hidden.
        }
    }

    private func update(_ id: String, name: String, input: [String: Any], output: String?, failed: Bool) {
        if let index = items.lastIndex(where: { $0.toolID == id }) {
            items[index].output = output
            items[index].failed = failed
        } else {
            var entry = ChatItem(kind: .tool, text: "")
            entry.toolID = id
            entry.toolName = name
            entry.input = input
            entry.output = output
            entry.failed = failed
            items.append(entry)
        }
    }
}
