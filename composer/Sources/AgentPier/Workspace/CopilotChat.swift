import Foundation
import Observation

/// One Copilot CLI connection over newline-delimited Agent Client Protocol.
@MainActor
@Observable
final class CopilotChat: AgentChat {
    private(set) var items: [ChatItem] = []
    private(set) var approvals: [ApprovalRequest] = []
    private(set) var turn = TurnState()
    private(set) var ended = false
    private(set) var sessionID: String?
    private(set) var answered: Bool
    var onResumeFailed: ((ResumeFailure) -> Void)?
    var onReturned: (([Draft], Bool) -> Void)?
    var undelivered: [Draft] { pending.map { [$0] } ?? [] }

    private let directory: String
    private let tab: UUID
    private let model: String?
    private let effort: String?
    @ObservationIgnored private var connection: Connection?
    @ObservationIgnored private var pending: Draft?
    @ObservationIgnored private var userItem: UUID?
    @ObservationIgnored private var loadedHistory = false
    @ObservationIgnored private var approvalOptions: [String: (id: Any, toolID: String, choices: [String: String])] = [:]

    private final class Connection {
        let process = Process()
        let input = Pipe()
        var buffer = Data()
        var ready = false
        var loading = false
        var history: [ChatItem] = []
        var tools: [String: [String: Any]] = [:]

        func write(_ message: [String: Any]) {
            guard var data = try? JSONSerialization.data(withJSONObject: message) else { return }
            data.append(0x0A)
            try? input.fileHandleForWriting.write(contentsOf: data)
        }

        func close() {
            try? input.fileHandleForWriting.close()
            Task {
                try? await Task.sleep(for: .seconds(2))
                if process.isRunning { process.terminate() }
                try? await Task.sleep(for: .seconds(2))
                if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            }
        }
    }

    init(directory: String, model: String?, effort: String?, prompt: Draft, tab: UUID, resuming id: String?) {
        self.directory = directory
        self.model = model
        self.effort = effort
        self.tab = tab
        sessionID = id
        answered = id != nil
        _ = send(prompt)
    }

    func send(_ draft: Draft) -> Bool {
        guard !draft.isEmpty, !ended, !turn.busy else { return false }
        guard draft.attachments.isEmpty, draft.skill == nil else {
            items.append(ChatItem(kind: .notice, text: "Send a text message to Copilot."))
            return false
        }
        let item = ChatItem(kind: .user, text: draft.text)
        items.append(item)
        userItem = item.id
        pending = draft
        turn.busy = true
        if let connection { prompt(on: connection) } else { connect() }
        return true
    }

    func interrupt() {
        guard turn.busy else { return }
        if let sessionID {
            connection?.write(["jsonrpc": "2.0", "method": "session/cancel", "params": ["sessionId": sessionID]])
        }
        for card in approvals { answer(card, kind: nil) }
        let unsent = connection?.ready != true ? pending : nil
        close()
        items.stopTools()
        if let unsent {
            items.removeAll { $0.id == userItem }
            onReturned?([unsent], answered)
        }
        pending = nil
        turn.stopped = true
        turn.busy = false
    }

    func stop() {
        interrupt()
        close()
        ended = true
    }

    func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {
        guard always ? !request.suggestions.isEmpty : request.offersAllow else { return }
        answer(request, kind: always ? "allow_always" : "allow_once")
    }

    func deny(_ request: ApprovalRequest) {
        answer(request, kind: "reject_once")
    }

    private func answer(_ request: ApprovalRequest, kind: String?) {
        guard approvals.contains(where: { $0.shownID == request.shownID }),
              let ask = approvalOptions.removeValue(forKey: request.id) else { return }
        approvals.removeAll { $0.id == request.id }
        let option = kind.flatMap { ask.choices[$0] }
        let outcome = option.map { ["outcome": "selected", "optionId": $0] } ?? ["outcome": "cancelled"]
        connection?.write(["jsonrpc": "2.0", "id": ask.id, "result": ["outcome": outcome]])
    }

    private func connect() {
        // Report launch failures after DeferredChat has installed its callbacks.
        Task { [weak self] in
            guard let self, self.turn.busy, self.connection == nil else { return }
            do { try self.open() }
            catch { self.fail(error.localizedDescription) }
        }
    }

    private func open() throws {
        guard let executable = ExecutableLocator.find("copilot") else { throw ProcessError.notFound("copilot") }
        let link = Connection()
        let output = Pipe()
        let process = link.process
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = ["--acp", "--stdio", "--no-auto-update"]
        if let effort { process.arguments? += ["--reasoning-effort", effort] }
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        process.environment = CopilotProvider.environment()
        process.standardInput = link.input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        let descriptor = link.input.fileHandleForWriting.fileDescriptor
        _ = fcntl(descriptor, F_SETNOSIGPIPE, 1)
        _ = fcntl(descriptor, F_SETFD, FD_CLOEXEC)
        output.fileHandleForReading.readabilityHandler = { [weak self, weak link] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    if let link { self?.receive(data, from: link) }
                }
            }
        }
        do { try AgentRecords.run(process, tab: tab) }
        catch {
            output.fileHandleForReading.readabilityHandler = nil
            throw error
        }
        connection = link
        request(1, "initialize", ["protocolVersion": 1, "clientCapabilities": [:]], on: link)
        Task { [weak self, weak link] in
            try? await Task.sleep(for: .seconds(30))
            guard let self, let link, self.connection === link, !link.ready else { return }
            self.fail("Copilot did not open the chat in time.")
        }
    }

    private func request(_ id: Int, _ method: String, _ params: [String: Any], on link: Connection) {
        link.write(["jsonrpc": "2.0", "id": id, "method": method, "params": params])
    }

    private func prompt(on link: Connection) {
        guard let sessionID, let pending else { return }
        request(4, "session/prompt", [
            "sessionId": sessionID, "prompt": [["type": "text", "text": pending.text]],
        ], on: link)
    }

    private func receive(_ data: Data, from link: Connection) {
        guard connection === link else { return }
        guard !data.isEmpty else { return fail("Copilot closed the connection.") }
        link.buffer.append(data)
        while connection === link, let newline = link.buffer.firstIndex(of: 0x0A) {
            let line = Data(link.buffer[..<newline])
            link.buffer.removeSubrange(...newline)
            guard let message = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
            if let method = message["method"] as? String {
                handle(method, message: message, on: link)
            } else if let id = message["id"] as? Int {
                reply(id, message: message, on: link)
            }
        }
    }

    private func reply(_ id: Int, message: [String: Any], on link: Connection) {
        if let error = message["error"] as? [String: Any] {
            let text = error["message"] as? String ?? "Copilot could not complete the request."
            if error["code"] as? Int == -32000 {
                return fail("\(text). Sign in with `copilot login` in Terminal and try again.")
            }
            if id == 2, sessionID != nil, let pending,
               ["session not found", "no session found", "session does not exist"].contains(where: {
                   text.localizedCaseInsensitiveContains($0)
               }) {
                close()
                self.pending = nil
                ended = true
                turn.stopped = true
                turn.busy = false
                onResumeFailed?(ResumeFailure(reason: text, unsent: pending.text))
                return
            }
            return fail(text)
        }
        guard let result = message["result"] as? [String: Any] else { return }
        switch id {
        case 1:
            guard result["protocolVersion"] as? Int == 1 else { return fail("Copilot did not support ACP version 1.") }
            var params: [String: Any] = ["cwd": directory, "mcpServers": []]
            if let sessionID {
                params["sessionId"] = sessionID
                link.loading = !loadedHistory && items.allSatisfy { $0.kind != .assistant }
                request(2, "session/load", params, on: link)
            } else {
                request(2, "session/new", params, on: link)
            }
        case 2:
            sessionID = (result["sessionId"] as? String) ?? sessionID
            guard let sessionID else { return fail("Copilot did not return a session ID.") }
            if link.loading, let userItem, let index = items.firstIndex(where: { $0.id == userItem }) {
                items.insert(contentsOf: link.history, at: index)
                loadedHistory = true
            }
            link.loading = false
            link.history = []
            if let model, model != "auto" {
                request(3, "session/set_model", ["sessionId": sessionID, "modelId": model], on: link)
            } else {
                link.ready = true
                prompt(on: link)
            }
        case 3:
            link.ready = true
            prompt(on: link)
        case 4:
            if pending != nil { answered = true }
            pending = nil
            approvals = []
            approvalOptions = [:]
            items.stopTools()
            turn.busy = false
        default:
            break
        }
    }

    private func handle(_ method: String, message: [String: Any], on link: Connection) {
        let params = message["params"] as? [String: Any] ?? [:]
        if let id = message["id"] {
            if method == "session/request_permission", let tool = params["toolCall"] as? [String: Any],
               let toolID = tool["toolCallId"] as? String,
               let options = params["options"] as? [[String: Any]], link.ready,
               params["sessionId"] as? String == sessionID {
                acceptedPrompt()
                let merged = mergeTool(tool, id: toolID, on: link)
                showApproval(id, toolID: toolID, tool: merged, options: options)
            } else {
                link.write(["jsonrpc": "2.0", "id": id, "error": ["code": -32601, "message": "Unsupported request."]])
            }
            return
        }
        guard method == "session/update", params["sessionId"] as? String == sessionID,
              let update = params["update"] as? [String: Any], let kind = update["sessionUpdate"] as? String else { return }
        switch kind {
        case "agent_message_chunk", "user_message_chunk":
            guard let content = update["content"] as? [String: Any], let text = content["text"] as? String else { return }
            if link.loading {
                Self.append(text, kind: kind == "user_message_chunk" ? .user : .assistant, to: &link.history)
            } else if link.ready, kind == "agent_message_chunk" {
                acceptedPrompt()
                Self.append(text, kind: .assistant, to: &items)
            }
        case "tool_call", "tool_call_update":
            if link.ready, let id = update["toolCallId"] as? String {
                acceptedPrompt()
                let merged = mergeTool(update, id: id, on: link)
                toolUpdate(merged)
                refreshApprovals(toolID: id, tool: merged)
            }
        default:
            break
        }
    }

    private static func append(_ text: String, kind: ChatItem.Kind, to items: inout [ChatItem]) {
        if let last = items.indices.last, items[last].kind == kind { items[last].text += text }
        else { items.append(ChatItem(kind: kind, text: text)) }
    }

    private func acceptedPrompt() {
        answered = true
        pending = nil
    }

    private func mergeTool(_ update: [String: Any], id: String, on link: Connection) -> [String: Any] {
        let merged = (link.tools[id] ?? [:]).merging(update.filter { !($0.value is NSNull) }) { _, new in new }
        link.tools[id] = merged
        return merged
    }

    private func toolUpdate(_ tool: [String: Any]) {
        guard let id = tool["toolCallId"] as? String else { return }
        let title = tool["title"] as? String
        let input = tool["rawInput"] as? [String: Any]
        let status = tool["status"] as? String
        if !items.contains(where: { $0.toolID == id }) {
            items.append(ChatItem(kind: .tool, text: title ?? "Tool", toolID: id, toolName: title ?? "Tool"))
        }
        guard let index = items.firstIndex(where: { $0.toolID == id }) else { return }
        if let title { items[index].toolName = title; items[index].text = title }
        if let input { items[index].input = input }
        if let text = tool["rawOutput"] as? String { items[index].output = text }
        if status == "completed" { items[index].state = .done }
        if status == "failed" { items[index].state = .failed }
    }

    private func showApproval(_ id: Any, toolID: String, tool: [String: Any], options: [[String: Any]]) {
        let key = UUID().uuidString
        var choices: [String: String] = [:]
        for option in options {
            if let kind = option["kind"] as? String, let value = option["optionId"] as? String { choices[kind] = value }
        }
        approvalOptions[key] = (id, toolID, choices)
        approvals.append(card(key, version: 0, tool: tool, choices: choices))
    }

    private func refreshApprovals(toolID: String, tool: [String: Any]) {
        for index in approvals.indices {
            let previous = approvals[index]
            guard let ask = approvalOptions[previous.id], ask.toolID == toolID else { continue }
            let updated = card(previous.id, version: previous.version + 1, tool: tool, choices: ask.choices)
            if updated.blocks != previous.blocks || updated.reason != previous.reason || updated.folder != previous.folder {
                approvals[index] = updated
            }
        }
    }

    private func card(_ key: String, version: Int, tool: [String: Any], choices: [String: String]) -> ApprovalRequest {
        let input = tool["rawInput"] as? [String: Any] ?? [:]
        let title = tool["title"] as? String ?? "Run this tool"
        var blocks = ApprovalRequest.blocks(input)
        if let raw = tool["rawInput"] as? String { blocks.append(.init(text: raw)) }
        for item in tool["content"] as? [[String: Any]] ?? [] {
            if item["type"] as? String == "diff", let path = item["path"] as? String {
                if let old = item["oldText"] as? String { blocks.append(.init(label: path, text: old, kind: .removed)) }
                if let new = item["newText"] as? String { blocks.append(.init(label: path, text: new, kind: .added)) }
            }
        }
        for location in tool["locations"] as? [[String: Any]] ?? [] {
            if let path = location["path"] as? String { blocks.append(.init(label: "File", text: path)) }
        }
        let described = !blocks.isEmpty
        return ApprovalRequest(id: key, toolName: title, input: input,
                               suggestions: described ? choices["allow_always"].map { [$0] } ?? [] : [],
                               title: "Allow Copilot to run this action?", reason: title, folder: input["cwd"] as? String ?? directory,
                               blocks: blocks, version: version, offersAllow: described && choices["allow_once"] != nil)
    }

    private func close() {
        connection?.close()
        connection = nil
        approvals = []
        approvalOptions = [:]
    }

    private func fail(_ reason: String) {
        close()
        if let pending {
            items.removeAll { $0.id == userItem }
            onReturned?([pending], answered)
        }
        pending = nil
        items.stopTools()
        items.append(ChatItem(kind: .notice, text: reason))
        turn.stopped = true
        turn.busy = false
    }
}
