import Foundation

/// Reads a past conversation from the agent that owns it. Read-only.
enum SessionHistory {
    /// `ChatItem` holds JSON values, which are never changed after parsing.
    struct Loaded: @unchecked Sendable {
        var items: [ChatItem] = []
        var name: String?
        /// The agent no longer has this conversation, so it cannot continue.
        var missing = false
        var unreadable = false
        /// What the conversation last ran with, if loading it tells.
        var choice = LaunchPreference()
    }

    private static let limit = 200
    /// The name of an image whose own name is not saved.
    static let image = "Image"

    static func load(id: String, agent: AgentID, directory: String = NSHomeDirectory(),
                     upTo: String? = nil) async -> Loaded {
        guard agent.isKnown else { return Loaded(unreadable: true) }
        let codex = ExecutableLocator.find("codex")
        return await Task.detached(priority: .userInitiated) {
            var loaded = switch agent.provider {
            case .claude: claude(id: id, home: agent.claudeConfigDirectory, upTo: upTo)
            case .codex: self.codex(id: id, path: codex, environment: agent.processEnvironment, upTo: upTo)
            case .copilot, .gemini: acp(agent.provider, id: id, name: agent.label, directory: directory)
            }
            loaded.items.stopTools()
            if loaded.items.count > limit {
                loaded.items = [ChatItem(kind: .notice, text: "Showing the latest part of this conversation.")]
                    + loaded.items.suffix(limit)
            }
            return loaded
        }.value
    }

    // MARK: Copilot and Gemini

    /// Both replay a conversation when it is loaded. No message is sent.
    private static func acp(_ kind: ProviderKind, id: String, name: String, directory: String) -> Loaded {
        do {
            let (result, updates) = try ACP.run(kind, directory: directory, timeout: 20) { call, updates in
                let result = try call("session/load", ["sessionId": id, "cwd": directory, "mcpServers": []])
                return (result, updates())
            }
            var items: [ChatItem] = []
            var tools: [String: [String: Any]] = [:]
            for update in updates {
                switch update["sessionUpdate"] as? String {
                case "user_message_chunk": appendACP(update, as: .user, to: &items)
                case "agent_message_chunk": appendACP(update, as: .assistant, to: &items)
                case "tool_call", "tool_call_update":
                    guard let id = update["toolCallId"] as? String else { continue }
                    let tool = (tools[id] ?? [:]).merging(update.filter { !($0.value is NSNull) }) { $1 }
                    tools[id] = tool
                    applyACP(tool: tool, to: &items)
                default: break
                }
            }
            let title = updates.last { $0["sessionUpdate"] as? String == "session_info_update" && $0["title"] is String }
            let choice = LaunchPreference(model: CopilotProvider.option("model", in: result)?.current,
                                          effort: CopilotProvider.option(kind.effortOption, in: result)?.current)
            return Loaded(items: items, name: (title?["title"] as? String)?.firstLine ?? name, choice: choice)
        } catch {
            let missing = (error as? ACPError)?.code == -32002
            return Loaded(name: name, missing: missing, unreadable: !missing)
        }
    }

    static func appendACP(_ update: [String: Any], as kind: ChatItem.Kind, to items: inout [ChatItem]) {
        guard let text = (update["content"] as? [String: Any])?["text"] as? String else { return }
        if let last = items.indices.last, items[last].kind == kind { items[last].text += text }
        else { items.append(ChatItem(kind: kind, text: text)) }
    }

    static func applyACP(tool: [String: Any], to items: inout [ChatItem]) {
        guard let id = tool["toolCallId"] as? String else { return }
        let title = tool["title"] as? String
        if !items.contains(where: { $0.toolID == id }) {
            items.append(ChatItem(kind: .tool, text: title ?? "Tool", toolID: id, toolName: title ?? "Tool"))
        }
        guard let index = items.firstIndex(where: { $0.toolID == id }) else { return }
        if let title { items[index].toolName = title; items[index].text = title }
        if let input = tool["rawInput"] as? [String: Any] { items[index].input = input }
        // An object with the output, or with why there is none.
        let output = tool["rawOutput"] as? [String: Any]
        if let text = tool["rawOutput"] as? String ?? output?["content"] as? String ?? output?["message"] as? String {
            items[index].output = text
        }
        if tool["status"] as? String == "completed" { items[index].state = .done }
        if tool["status"] as? String == "failed" { items[index].state = .failed }
    }

    // MARK: Codex

    private static func codex(id: String, path: String?, environment: [String: String], upTo: String?) -> Loaded {
        guard let path else { return Loaded(unreadable: true) }
        do {
            let result = try AppServerSession.run(codexPath: path, environment: environment, timeout: 20) { call in
                try call("thread/read", ["threadId": id, "includeTurns": true])
            }
            guard let thread = result["thread"] as? [String: Any] else { return Loaded(unreadable: true) }
            return parseCodex(thread, upTo: upTo)
        } catch {
            let text = error.localizedDescription
            let missing = isMissing(text)
            return Loaded(missing: missing, unreadable: !missing)
        }
    }

    /// Codex's error says that the conversation itself is gone.
    static func isGone(_ error: String) -> Bool {
        ["no rollout", "missing source rollout"].contains { error.contains($0) }
    }

    /// Wider, for `thread/read` only. When resuming, something else, such as a
    /// model provider, may be what was not found.
    static func isMissing(_ error: String) -> Bool {
        isGone(error) || ["not loaded", "not found"].contains { error.contains($0) }
    }

    static func parseCodex(_ thread: [String: Any], upTo: String? = nil) -> Loaded {
        var turns = thread["turns"] as? [[String: Any]] ?? []
        if let end = turns.firstIndex(where: { $0["id"] as? String == upTo }) { turns = Array(turns[...end]) }
        let items = turns.flatMap { turn in
            (turn["items"] as? [[String: Any]] ?? []).compactMap {
                codexItem($0, done: $0["status"] as? String != "inProgress", stopped: turn["status"] as? String == "interrupted")
            }
        }
        let name = [thread["name"], thread["preview"]].compactMap { $0 as? String }.first { !$0.isEmpty }.map(Draft.title)
        return Loaded(items: items, name: name)
    }

    /// Shared by the live chat and saved conversations. Nil for what stays hidden.
    /// `stopped`: its turn was.
    static func codexItem(_ item: [String: Any], done: Bool, stopped: Bool = false) -> ChatItem? {
        let id = item["id"] as? String, status = item["status"] as? String
        func text(_ kind: ChatItem.Kind, _ text: String?) -> ChatItem? {
            text.flatMap { $0.isEmpty ? nil : ChatItem(kind: kind, text: $0, toolID: id) }
        }
        func tool(_ name: String, _ input: [String: Any], output: String = "") -> ChatItem {
            let code = item["exitCode"] as? Int ?? 0
            let failed = status == "failed" || status == "declined" || code != 0
            // Codex has no state for a command that it ended, only these codes.
            let ended = stopped && [-1, 130, 137, 143].contains(code)
            return ChatItem(kind: .tool, text: "", toolID: id, toolName: name, input: input, output: done ? output : nil,
                            state: !done ? .running : ended ? .stopped : failed ? .failed : .done)
        }
        switch item["type"] as? String {
        case "userMessage":
            let parts = item["content"] as? [[String: Any]] ?? []
            let typed = parts.compactMap { $0["text"] as? String }.joined(separator: "\n")
            let (own, files) = Draft.read(typed)
            let images = parts.compactMap { part -> String? in
                switch part["type"] as? String {
                case "localImage": (part["path"] as? String).map { ($0 as NSString).lastPathComponent }
                case "image": image
                default: nil
                }
            }
            guard !own.isEmpty || !files.isEmpty || !images.isEmpty else { return nil }
            // Codex does not say which messages were answers on a card.
            return ChatItem(kind: .user, text: own, toolID: id, isAnswer: typed == CodexChat.noAnswer, attachments: images + files)
        case "agentMessage":
            return text(.assistant, item["text"] as? String)
        case "commandExecution":
            let command = item["command"] as? String ?? ""
            var shown = tool("Bash", ["command": command], output: item["aggregatedOutput"] as? String ?? "")
            shown.activity = .shell(command, in: item["cwd"] as? String)
            // `rg` and `grep` end with 1 when nothing matches.
            if case .looks(let looks) = shown.activity, looks.last?.kind == .searched, shown.state == .failed, status != "declined",
               item["exitCode"] as? Int == 1, shown.output?.allSatisfy(\.isWhitespace) == true { shown.state = .done }
            return shown
        case "fileChange":
            let changes = item["changes"] as? [[String: Any]] ?? []
            let paths = changes.compactMap { $0["path"] as? String }
            let lines = changes.map { change in
                "\((change["kind"] as? [String: Any])?["type"] as? String ?? "update") \(change["path"] as? String ?? "")"
            }
            var shown = tool("Edit", ["file_path": paths.joined(separator: ", ")], output: lines.joined(separator: "\n"))
            let edits = changes.compactMap { FileEdit.codex($0, done: shown.state == .done) }
            if !edits.isEmpty { shown.activity = .edits(edits) }
            return shown
        case "mcpToolCall":
            var shown = tool("\(item["server"] as? String ?? "mcp"):\(item["tool"] as? String ?? "tool")",
                             item["arguments"] as? [String: Any] ?? [:])
            shown.activity = .tool(shown.toolName, shown.input)
            guard done, shown.activity != nil else { return shown }
            let result = (item["result"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
            shown.output = (item["error"] as? [String: Any])?["message"] as? String ?? result.compactMap { $0["text"] as? String }.joined(separator: "\n")
            if case .command = shown.activity, shown.state == .done, ToolActivity.saysFailed(shown.output ?? "") { shown.state = .failed }
            return shown
        case "webSearch":
            return tool("Search", ["query": item["query"] as? String ?? ""])
        default:
            return nil // Reasoning, plans and the like.
        }
    }

    // MARK: Claude

    enum ClaudeFile { case found(URL), missing, unreadable }

    static func claudeFile(id: String, home: URL) -> ClaudeFile {
        // The id becomes part of a path, so accept nothing but a UUID.
        guard UUID(uuidString: id) != nil else { return .missing }
        let projects = home.appendingPathComponent("projects").resolvingSymlinksInPath()
        guard let folders = try? FileManager.default.contentsOfDirectory(at: projects, includingPropertiesForKeys: nil)
        else { return .unreadable }
        let files = folders.map { $0.appendingPathComponent("\(id).jsonl") }
        return files.first { FileManager.default.fileExists(atPath: $0.path) }.map(ClaudeFile.found) ?? .missing
    }

    private static func claude(id: String, home: URL?, upTo: String?) -> Loaded {
        guard let home else { return Loaded(missing: true) }
        switch claudeFile(id: id, home: home) {
        case .missing: return Loaded(missing: true)
        case .unreadable: return Loaded(unreadable: true)
        case .found(let file):
            guard let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { return Loaded(unreadable: true) }
            return parseClaude(data, upTo: upTo)
        }
    }

    /// Claude's docs call this format internal, so anything unknown is skipped
    /// and a file with no messages counts as unreadable.
    /// ponytail: reads the file in order; follow `parentUuid` if rewound branches bother you.
    static func parseClaude(_ data: Data, upTo: String? = nil) -> Loaded {
        var items: [ChatItem] = []
        var customTitle: String?, aiTitle: String?
        for line in data.split(separator: 0x0A) {
            guard let entry = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
            if isHidden(entry) { continue }
            let body = entry["message"] as? [String: Any]
            switch entry["type"] as? String {
            case "custom-title": customTitle = entry["customTitle"] as? String
            case "ai-title": aiTitle = entry["aiTitle"] as? String
            case "assistant": ClaudeChat.appendAssistant(body, text: true, to: &items)
            case "user":
                ClaudeChat.applyToolResults(entry, to: &items)
                items += userItems(body)
            default: break
            }
            if let upTo, entry["uuid"] as? String == upTo { break }
        }
        return Loaded(items: items, name: customTitle ?? aiTitle ?? items.first { $0.kind == .user }?.title,
                      unreadable: items.isEmpty)
    }

    // MARK: Fork

    /// The user's messages of a saved Claude or Codex conversation. Nil if it cannot be read.
    static func segments(id: String, agent: AgentID, upTo: String? = nil) async -> [ChatFork.Segment]? {
        let codex = ExecutableLocator.find("codex")
        return await Task.detached(priority: .userInitiated) { () -> [ChatFork.Segment]? in
            switch agent.provider {
            case .claude:
                guard let home = agent.claudeConfigDirectory, case .found(let file) = claudeFile(id: id, home: home),
                      let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { return nil }
                return claudeSegments(data, upTo: upTo)
            case .codex:
                guard let codex, let result = try? AppServerSession.run(codexPath: codex, environment: agent.processEnvironment, timeout: 20, { call in
                    try call("thread/read", ["threadId": id, "includeTurns": true])
                }), let thread = result["thread"] as? [String: Any] else { return nil }
                return codexSegments(thread, upTo: upTo)
            case .copilot, .gemini:
                return nil
            }
        }.value
    }

    static func claudeSegments(_ data: Data, upTo: String? = nil) -> [ChatFork.Segment] {
        var segments: [ChatFork.Segment] = []
        for line in data.split(separator: 0x0A) {
            guard let entry = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
            let id = entry["uuid"] as? String
            if !isHidden(entry) {
                switch entry["type"] as? String {
                case "user": segments += userItems(entry["message"] as? [String: Any]).map { ChatFork.Segment(text: $0.text) }
                case "assistant" where !segments.isEmpty: segments[segments.count - 1].anchor = id
                default: break
                }
            }
            if let upTo, id == upTo { break }
        }
        return segments
    }

    static func codexSegments(_ thread: [String: Any], upTo: String? = nil) -> [ChatFork.Segment] {
        var segments: [ChatFork.Segment] = []
        for turn in thread["turns"] as? [[String: Any]] ?? [] {
            let id = turn["id"] as? String
            // A turn that runs cannot be forked through.
            let anchor = turn["status"] as? String == "inProgress" ? nil : id
            for item in turn["items"] as? [[String: Any]] ?? [] where item["type"] as? String == "userMessage" {
                if let shown = codexItem(item, done: true) { segments.append(.init(text: shown.text, anchor: anchor)) }
            }
            if let upTo, id == upTo { break }
        }
        return segments
    }

    /// Subagents, and what Claude Code wrote for the model only.
    static func isHidden(_ entry: [String: Any]) -> Bool {
        ["isSidechain", "isMeta", "isCompactSummary"].contains { entry[$0] as? Bool == true }
    }

    /// What the user wrote and attached. Claude does not save the names of images.
    private static func userItems(_ body: [String: Any]?) -> [ChatItem] {
        let blocks = body?["content"] as? [[String: Any]] ?? []
        let texts = (body?["content"] as? String).map { [$0] } ?? blocks.compactMap { $0["text"] as? String }
        var items = texts.compactMap(typed).map { text in
            let (own, files) = Draft.read(text)
            return ChatItem(kind: .user, text: own, attachments: files)
        }
        let images = blocks.filter { $0["type"] as? String == "image" }.map { _ in image }
        if !images.isEmpty {
            if items.isEmpty { items.append(ChatItem(kind: .user, text: "")) }
            items[items.count - 1].attachments.insert(contentsOf: images, at: 0)
        }
        return items
    }

    /// What the user typed in a message, or the names of what it held instead.
    static func typedTexts(_ body: [String: Any]?) -> [String] { userItems(body).map(\.title) }

    /// What the user typed, or nil for text Claude Code added itself.
    private static func typed(_ text: String) -> String? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        func tag(_ name: String) -> String? {
            guard let start = text.range(of: "<\(name)>"),
                  let end = text.range(of: "</\(name)>", range: start.upperBound..<text.endIndex) else { return nil }
            return String(text[start.upperBound..<end.lowerBound])
        }
        if text.hasPrefix("<command-") {
            return tag("command-name").map { "\($0) \(tag("command-args") ?? "")".trimmingCharacters(in: .whitespaces) }
        }
        let added = ["<local-command", "<system-reminder", "[Image: source:", "<task-notification", "<bash-", "[Request interrupted",
                     // From the VS Code extension and the desktop app.
                     "<ide_opened_file", "<ide_selection", "<browser_instruction", "<ci-monitor-event", "<create-pr-command", "<scheduled-task"]
        return text.isEmpty || added.contains(where: text.hasPrefix) ? nil : text
    }
}
