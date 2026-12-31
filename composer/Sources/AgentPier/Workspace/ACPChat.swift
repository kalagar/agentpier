import Foundation
import Observation

/// One Copilot or Antigravity (Gemini) CLI connection over newline-delimited Agent Client Protocol.
@MainActor
@Observable
final class ACPChat: AgentChat {
    private(set) var items: [ChatItem] = []
    private(set) var approvals: [ApprovalRequest] = []
    private(set) var turn = TurnState()
    private(set) var ended = false
    private(set) var sessionID: String?
    private(set) var answered: Bool
    var onResumeFailed: ((ResumeFailure) -> Void)?
    var onReturned: (([Draft], Bool) -> Void)?
    /// Only Copilot gets AgentPier's tools: these two and the next.
    @ObservationIgnored var onSendToOther: ((String) -> String?)?
    /// Only Copilot gets the browser tools.
    @ObservationIgnored var onBrowser: ((AgentBrowser.Action) async -> AgentBrowser.Answer)?
    @ObservationIgnored var browserElement: ((Int) -> String?)?
    private let kind: ProviderKind
    /// The CLI's own level. A new one counts at once.
    private(set) var permission: PermissionMode?
    var undelivered: [Draft] { pending.map { [$0] } ?? [] }

    private let directory: String
    private let tab: UUID
    private let model: String?
    private let effort: String?
    /// The conversation existed before this chat, with a model of its own.
    private let resumed: Bool
    @ObservationIgnored private var connection: Connection?
    @ObservationIgnored private var pending: Draft?
    @ObservationIgnored private var userItem: UUID?
    @ObservationIgnored private var approvalOptions: [String: (id: Any, toolID: String, choices: [String: String])] = [:]

    /// Cards for browser calls that Copilot did not ask about, by card.
    @ObservationIgnored private var held: [String: (request: String, answer: CheckedContinuation<Bool, Never>)] = [:]

    private final class Connection {
        let process = Process()
        let input = Pipe()
        var buffer = Data()
        var ready = false
        /// The choices of the tab that Copilot has yet to take.
        var settings: [String] = []
        var permissionSent = false
        var tools: [String: [String: Any]] = [:]
        var server: BrowserServer?
        /// Tool calls of the browser server, by tool call id, and those that the user allowed.
        var browserCalls: [String: String] = [:]
        var allowed: Set<String> = []
        /// Calls that send to the other chat.
        var sendCalls: Set<String> = []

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

    init(kind: ProviderKind = .copilot, directory: String, model: String?, effort: String?, permission: PermissionMode = .manual,
         prompt: Draft, tab: UUID, resuming id: String?) {
        self.kind = kind
        self.permission = permission
        self.directory = directory
        self.model = model
        self.effort = effort
        self.tab = tab
        sessionID = id
        resumed = id != nil
        answered = id != nil
        _ = send(prompt)
    }

    func send(_ draft: Draft) -> Bool {
        guard !draft.isEmpty, !ended, !turn.busy else { return false }
        guard draft.attachments.isEmpty, draft.skills.isEmpty else {
            items.append(ChatItem(kind: .notice, text: "Send a text message to \(kind.name)."))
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

    func setPermission(_ mode: PermissionMode) {
        guard !ended, mode != permission else { return }
        permission = mode
        // Before that, it goes out with the other choices.
        if let connection, connection.permissionSent { set(kind.permissionOption, on: connection, id: 5) }
    }

    private func set(_ option: String, on link: Connection, id: Int) {
        guard let sessionID else { return }
        let value: String? = switch option {
        case "model": model ?? "auto"
        case kind.effortOption: effort
        default: permission?.acpValue(for: kind)
        }
        if option == kind.permissionOption { link.permissionSent = true }
        request(id, "session/set_config_option", ["sessionId": sessionID, "configId": option, "value": value ?? ""], on: link)
    }

    /// One choice at a time, then the message.
    private func configure(_ link: Connection) {
        guard !link.settings.isEmpty else {
            link.ready = true
            return prompt(on: link)
        }
        set(link.settings.removeFirst(), on: link, id: 3)
    }

    func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {
        guard always ? !request.suggestions.isEmpty : request.offersAllow else { return }
        answer(request, kind: always ? "allow_always" : "allow_once")
    }

    func deny(_ request: ApprovalRequest) {
        answer(request, kind: "reject_once")
    }

    private func answer(_ request: ApprovalRequest, kind: String?) {
        guard approvals.contains(where: { $0.shownID == request.shownID }) else { return }
        if let call = held.removeValue(forKey: request.id) {
            approvals.removeAll { $0.id == request.id }
            return call.answer.resume(returning: kind == "allow_once")
        }
        guard let ask = approvalOptions.removeValue(forKey: request.id) else { return }
        if kind == "allow_once", connection?.browserCalls[ask.toolID] != nil { connection?.allowed.insert(ask.toolID) }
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
        guard let executable = ExecutableLocator.find(kind.cli) else { throw ProcessError.notFound(kind.cli) }
        let link = Connection()
        let output = Pipe()
        let process = link.process
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = kind.acpArguments
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        process.environment = kind.acpEnvironment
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
        do {
            if kind == .copilot, onBrowser != nil || onSendToOther != nil {
                let server = try BrowserServer(sendToOther: { [weak self] message in
                    if let send = self?.onSendToOther { send(message) } else { SendToOther.unavailable }
                }) { [weak self, weak link] action, tool, input, call, request in
                    guard let self, let link, self.connection === link else { return AgentBrowser.unavailable }
                    return await self.useBrowser(action, tool: tool, input: input, call: call, request: request, on: link)
                }
                server.onCancel = { [weak self] request in self?.dropHeld { $0 == request } }
                link.server = server
            }
            try AgentRecords.run(process, tab: tab)
        } catch {
            link.server?.close()
            output.fileHandleForReading.readabilityHandler = nil
            throw error
        }
        connection = link
        request(1, "initialize", ["protocolVersion": 1, "clientCapabilities": [:]], on: link)
        Task { [weak self, weak link] in
            try? await Task.sleep(for: .seconds(30))
            guard let self, let link, self.connection === link, !link.ready else { return }
            self.fail("\(self.kind.name) did not open the chat in time.")
        }
    }

    /// Copilot asks before a call in Manual, and the card for that has no time limit.
    /// In Assisted its reviewer may allow a call by itself; then AgentPier asks here.
    private func useBrowser(_ action: AgentBrowser.Action, tool: String, input: [String: Any], call: String?,
                            request: String, on link: Connection) async -> AgentBrowser.Answer {
        guard let use = onBrowser else { return AgentBrowser.unavailable }
        let asked = call.map { link.allowed.remove($0) != nil } ?? false
        if !asked, permission != .allowAll {
            let key = UUID().uuidString
            guard let card = AgentBrowser.card(key, tool: tool, input: input, agent: kind.name,
                                               element: { browserElement?($0) }) else { return AgentBrowser.unavailable }
            let allowed = await withCheckedContinuation { answer in
                held[key] = (request, answer)
                approvals.append(card)
            }
            guard allowed else { return .text(AgentBrowser.declined, failed: true) }
        }
        return await use(action)
    }

    /// Takes away cards of calls that nobody waits for.
    private func dropHeld(_ which: (String) -> Bool = { _ in true }) {
        for (key, call) in held where which(call.request) {
            held[key] = nil
            approvals.removeAll { $0.id == key }
            call.answer.resume(returning: false)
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
        guard !data.isEmpty else { return fail("\(kind.name) closed the connection.") }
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
            let text = error["message"] as? String ?? "\(kind.name) could not complete the request."
            if error["code"] as? Int == -32000 {
                return fail("\(text). Sign in to \(kind.name) in Settings and try again.")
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
            guard result["protocolVersion"] as? Int == 1 else { return fail("\(kind.name) did not support ACP version 1.") }
            guard let server = link.server else { return openSession(with: [], on: link) }
            Task {
                let entry = await server.entry()
                guard connection === link else { return }
                openSession(with: entry.map { [$0] } ?? [], on: link)
            }
        case 2:
            sessionID = (result["sessionId"] as? String) ?? sessionID
            guard sessionID != nil else { return fail("\(kind.name) did not return a session ID.") }
            // Copilot's Auto has no effort levels. Gemini has no Auto: without a choice it keeps its own.
            // Without a choice, an earlier conversation keeps its model.
            let picksModel = model != nil || (kind == .copilot && !resumed)
            let picksEffort = effort != nil && (kind == .gemini || (model ?? "auto") != "auto")
            link.settings = (picksModel ? ["model"] : []) + (picksEffort ? [kind.effortOption] : []) + [kind.permissionOption]
            configure(link)
        case 3:
            configure(link)
        case 4:
            if pending != nil { answered = true }
            pending = nil
            dropHeld()
            approvals = []
            approvalOptions = [:]
            items.stopTools()
            turn.busy = false
        default:
            break
        }
    }

    private func openSession(with servers: [[String: Any]], on link: Connection) {
        var params: [String: Any] = ["cwd": directory, "mcpServers": servers]
        if let sessionID {
            // The earlier messages that Copilot replays are already in the tab.
            params["sessionId"] = sessionID
            request(2, "session/load", params, on: link)
        } else {
            request(2, "session/new", params, on: link)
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
                // No card: the prompt waits in the other chat for the user.
                if link.sendCalls.contains(toolID), let allow = options.first(where: { $0["kind"] as? String == "allow_once" }),
                   let option = allow["optionId"] as? String {
                    return link.write(["jsonrpc": "2.0", "id": id, "result": ["outcome": ["outcome": "selected", "optionId": option]]])
                }
                showApproval(id, toolID: toolID, tool: merged, options: options)
            } else {
                link.write(["jsonrpc": "2.0", "id": id, "error": ["code": -32601, "message": "Unsupported request."]])
            }
            return
        }
        guard method == "session/update", params["sessionId"] as? String == sessionID,
              let update = params["update"] as? [String: Any], let kind = update["sessionUpdate"] as? String else { return }
        switch kind {
        case "agent_message_chunk":
            if link.ready {
                acceptedPrompt()
                SessionHistory.appendACP(update, as: .assistant, to: &items)
            }
        case "tool_call", "tool_call_update":
            if link.ready, let id = update["toolCallId"] as? String {
                acceptedPrompt()
                let merged = mergeTool(update, id: id, on: link)
                SessionHistory.applyACP(tool: merged, to: &items)
                refreshApprovals(toolID: id, tool: merged)
            }
        default:
            break
        }
    }

    private func acceptedPrompt() {
        answered = true
        pending = nil
    }

    private func mergeTool(_ update: [String: Any], id: String, on link: Connection) -> [String: Any] {
        // Copilot names the server only here, not in its permission request.
        if update["title"] as? String == "\(OpenChat.server)-\(SendToOther.tool)" { link.sendCalls.insert(id) }
        if let title = update["title"] as? String, title.hasPrefix("\(OpenChat.server)-browser_") {
            link.browserCalls[id] = String(title.dropFirst(OpenChat.server.count + 1))
        }
        let merged = (link.tools[id] ?? [:]).merging(update.filter { !($0.value is NSNull) }) { _, new in new }
        link.tools[id] = merged
        return merged
    }

    private func showApproval(_ id: Any, toolID: String, tool: [String: Any], options: [[String: Any]]) {
        let key = UUID().uuidString
        var choices: [String: String] = [:]
        for option in options {
            if let kind = option["kind"] as? String, let value = option["optionId"] as? String { choices[kind] = value }
        }
        approvalOptions[key] = (id, toolID, choices)
        approvals.append(card(key, toolID: toolID, version: 0, tool: tool, choices: choices))
    }

    private func refreshApprovals(toolID: String, tool: [String: Any]) {
        for index in approvals.indices {
            let previous = approvals[index]
            guard let ask = approvalOptions[previous.id], ask.toolID == toolID else { continue }
            let updated = card(previous.id, toolID: toolID, version: previous.version + 1, tool: tool, choices: ask.choices)
            if updated.blocks != previous.blocks || updated.reason != previous.reason || updated.folder != previous.folder {
                approvals[index] = updated
            }
        }
    }

    private func card(_ key: String, toolID: String, version: Int, tool: [String: Any],
                      choices: [String: String]) -> ApprovalRequest {
        let input = tool["rawInput"] as? [String: Any] ?? [:]
        // The title alone could be a shell command's description, so the input must fit too.
        if choices["allow_once"] != nil, let name = connection?.browserCalls[toolID],
           input.keys.allSatisfy(["url", "element", "text"].contains),
           let card = AgentBrowser.card(key, tool: name, input: input, agent: kind.name,
                                        element: { browserElement?($0) }, version: version) { return card }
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
                               title: "Allow \(kind.name) to run this action?", reason: title, folder: input["cwd"] as? String ?? directory,
                               blocks: blocks, version: version, offersAllow: described && choices["allow_once"] != nil)
    }

    private func close() {
        dropHeld()
        connection?.server?.close()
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
