import Foundation

/// The open sessions, by reference only. Never holds prompts, replies or names:
/// those are read back from the agents' own files.
struct SavedSessions: Codable, Equatable {
    struct Entry: Codable, Equatable {
        var id: String
        var agent: AgentID
        var project: String
        var model: String?
        var effort: String?
    }

    var version = 1
    var selected: String?
    var sessions: [Entry] = []

    private static var fileURL: URL {
        PreferencesStore.fileURL.deletingLastPathComponent().appendingPathComponent("sessions.json")
    }

    static func load() -> SavedSessions {
        guard let data = try? Data(contentsOf: fileURL),
              let saved = try? JSONDecoder().decode(SavedSessions.self, from: data) else { return SavedSessions() }
        return saved
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(self) else { return }
        try? FileManager.default.createDirectory(at: Self.fileURL.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        try? data.write(to: Self.fileURL, options: .atomic)
    }
}

/// Reads a past conversation from the agent that owns it. Read-only.
enum SessionHistory {
    /// `ChatItem` holds JSON values, which are never changed after parsing.
    struct Loaded: @unchecked Sendable {
        var items: [ChatItem] = []
        var name: String?
        /// The agent no longer has this conversation, so it cannot continue.
        var missing = false
        var unreadable = false
    }

    private static let limit = 200

    static func load(id: String, agent: AgentID) async -> Loaded {
        let codex = ExecutableLocator.find("codex")
        return await Task.detached(priority: .userInitiated) {
            var loaded = agent.provider == .claude
                ? claude(id: id, home: agent.claudeConfigDirectory)
                : self.codex(id: id, path: codex, environment: agent.processEnvironment)
            for index in loaded.items.indices where loaded.items[index].kind == .tool && loaded.items[index].output == nil {
                loaded.items[index].output = "Stopped before finishing."
                loaded.items[index].failed = true
            }
            if loaded.items.count > limit {
                loaded.items = [ChatItem(kind: .notice, text: "Showing the latest part of this conversation.")]
                    + loaded.items.suffix(limit)
            }
            return loaded
        }.value
    }

    // MARK: Codex

    private static func codex(id: String, path: String?, environment: [String: String]) -> Loaded {
        guard let path else { return Loaded(unreadable: true) }
        do {
            let result = try AppServerSession.run(codexPath: path, environment: environment, timeout: 20) { call in
                try call("thread/read", ["threadId": id, "includeTurns": true])
            }
            guard let thread = result["thread"] as? [String: Any] else { return Loaded(unreadable: true) }
            return parseCodex(thread)
        } catch {
            let text = error.localizedDescription
            let missing = ["not loaded", "not found", "no rollout"].contains { text.contains($0) }
            return Loaded(missing: missing, unreadable: !missing)
        }
    }

    static func parseCodex(_ thread: [String: Any]) -> Loaded {
        var items: [ChatItem] = []
        func tool(_ name: String, _ input: [String: Any], output: String?, failed: Bool) {
            items.append(ChatItem(kind: .tool, text: "", toolName: name, input: input, output: output, failed: failed))
        }
        for turn in thread["turns"] as? [[String: Any]] ?? [] {
            for item in turn["items"] as? [[String: Any]] ?? [] {
                let status = item["status"] as? String
                let running = status == "inProgress"
                switch item["type"] as? String {
                case "userMessage":
                    let parts = item["content"] as? [[String: Any]] ?? []
                    let text = parts.compactMap { $0["text"] as? String }.joined(separator: "\n")
                    if !text.isEmpty { items.append(ChatItem(kind: .user, text: text)) }
                case "agentMessage":
                    if let text = item["text"] as? String, !text.isEmpty { items.append(ChatItem(kind: .assistant, text: text)) }
                case "commandExecution":
                    tool("Bash", ["command": item["command"] as? String ?? ""],
                         output: running ? nil : item["aggregatedOutput"] as? String ?? "",
                         failed: (item["exitCode"] as? Int ?? 0) != 0)
                case "fileChange":
                    let changes = item["changes"] as? [[String: Any]] ?? []
                    let paths = changes.compactMap { $0["path"] as? String }
                    let lines = changes.map { change in
                        "\((change["kind"] as? [String: Any])?["type"] as? String ?? "update") \(change["path"] as? String ?? "")"
                    }
                    tool("Edit", ["file_path": paths.joined(separator: ", ")],
                         output: running ? nil : lines.joined(separator: "\n"),
                         failed: status == "failed" || status == "declined")
                case "mcpToolCall":
                    tool("\(item["server"] as? String ?? "mcp"):\(item["tool"] as? String ?? "tool")",
                         item["arguments"] as? [String: Any] ?? [:], output: running ? nil : "", failed: status == "failed")
                case "webSearch":
                    tool("Search", ["query": item["query"] as? String ?? ""], output: "", failed: false)
                default:
                    break  // The live chat hides the rest too.
                }
            }
        }
        let name = [thread["name"], thread["preview"]].compactMap { $0 as? String }.first { !$0.isEmpty }
        return Loaded(items: items, name: name)
    }

    // MARK: Claude

    private static func claude(id: String, home: URL?) -> Loaded {
        // The id becomes part of a path, so accept nothing but a UUID.
        guard let home, UUID(uuidString: id) != nil else { return Loaded(missing: true) }
        let projects = home.appendingPathComponent("projects")
        guard let folders = try? FileManager.default.contentsOfDirectory(at: projects, includingPropertiesForKeys: nil)
        else { return Loaded(unreadable: true) }
        let files = folders.map { $0.appendingPathComponent("\(id).jsonl") }
        guard let file = files.first(where: { FileManager.default.fileExists(atPath: $0.path) }) else { return Loaded(missing: true) }
        guard let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { return Loaded(unreadable: true) }
        return parseClaude(data)
    }

    /// Claude's docs call this format internal, so anything unknown is skipped
    /// and a file with no messages counts as unreadable.
    /// ponytail: reads the file in order; follow `parentUuid` if rewound branches bother you.
    static func parseClaude(_ data: Data) -> Loaded {
        var items: [ChatItem] = []
        var customTitle: String?, aiTitle: String?
        for line in data.split(separator: 0x0A) {
            guard let entry = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
            if ["isSidechain", "isMeta", "isCompactSummary"].contains(where: { entry[$0] as? Bool == true }) { continue }
            let body = entry["message"] as? [String: Any]
            switch entry["type"] as? String {
            case "custom-title": customTitle = entry["customTitle"] as? String
            case "ai-title": aiTitle = entry["aiTitle"] as? String
            case "assistant": ClaudeChat.appendAssistant(body, text: true, to: &items)
            case "user":
                ClaudeChat.applyToolResults(body, to: &items)
                let blocks = body?["content"] as? [[String: Any]] ?? []
                let texts = (body?["content"] as? String).map { [$0] } ?? blocks.compactMap { $0["text"] as? String }
                for text in texts.compactMap(typed) { items.append(ChatItem(kind: .user, text: text)) }
            default: break
            }
        }
        return Loaded(items: items, name: customTitle ?? aiTitle ?? items.first { $0.kind == .user }?.text,
                      unreadable: items.isEmpty)
    }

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
        let added = ["<local-command", "<system-reminder", "<task-notification", "<bash-", "[Request interrupted"]
        return text.isEmpty || added.contains(where: text.hasPrefix) ? nil : text
    }

    // MARK: Check

    /// `AgentPier --self-check`: both parsers against made-up conversations, then
    /// tab states, project and tab selection, and the days log.
    static func selfCheck() {
        func describe(_ items: [ChatItem]) -> [String] {
            items.map { "\($0.kind) \($0.kind == .tool ? "\($0.toolName) \($0.output ?? "nil") \($0.failed)" : $0.text)" }
        }
        let claude = parseClaude(Data("""
        not json
        {"type":"user","isMeta":true,"message":{"content":"hidden"}}
        {"type":"user","message":{"content":"Fix the bug"}}
        {"type":"assistant","isSidechain":true,"message":{"content":[{"type":"text","text":"subagent"}]}}
        {"type":"assistant","message":{"content":[{"type":"thinking","thinking":"hm"}]}}
        {"type":"assistant","message":{"content":[{"type":"tool_use","id":"t1","name":"Bash","input":{"command":"ls"}}]}}
        {"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"t1","is_error":true,"content":[{"type":"text","text":"boom"}]}]}}
        {"type":"assistant","message":{"content":[{"type":"text","text":"Done"}]}}
        {"type":"user","message":{"content":"<command-name>/cost</command-name><command-args>now</command-args>"}}
        {"type":"user","message":{"content":"<local-command-stdout>x</local-command-stdout>"}}
        {"type":"future-type","message":{"content":"?"}}
        {"type":"ai-title","aiTitle":"Bug fix"}
        """.utf8))
        precondition(describe(claude.items) == ["user Fix the bug", "tool Bash boom true", "assistant Done", "user /cost now"])
        precondition(claude.name == "Bug fix" && !claude.unreadable)
        precondition(parseClaude(Data("{\"type\":\"new\"}\n".utf8)).unreadable)

        let codex = parseCodex(["preview": "Add tests", "turns": [["items": [
            ["type": "userMessage", "content": [["type": "text", "text": "Add tests"]]],
            ["type": "reasoning"],
            ["type": "commandExecution", "command": "ls", "aggregatedOutput": "a", "exitCode": 1, "status": "failed"],
            ["type": "fileChange", "status": "completed", "changes": [["path": "a.swift", "kind": ["type": "add"]]]],
            ["type": "commandExecution", "command": "sleep", "status": "inProgress"],
            ["type": "agentMessage", "text": "Added"],
        ]]]])
        precondition(describe(codex.items) == ["user Add tests", "tool Bash a true", "tool Edit add a.swift false",
                                               "tool Bash nil false", "assistant Added"])
        precondition(codex.name == "Add tests")
        checkTabs()
        checkDaysLog()
        MainActor.assumeIsolated { checkStore() }
        print("Self-check passed.")
    }

    private static func checkTabs() {
        var turn = TurnState()
        func state(asking: Bool = false, ended: Bool = false, front: Bool = false, seen: Int = 0) -> TabState {
            TabState(turn: turn, asking: asking, ended: ended, front: front, seen: seen)
        }
        precondition(state() == .idle)
        turn.busy = true
        precondition(state() == .working && state(asking: true) == .needsYou && state(asking: true, ended: true) == .stopped)
        turn.busy = true // A second message during the turn does not end it.
        precondition(turn.finished == 0)
        turn.busy = false
        precondition(state() == .finished && state(front: true) == .idle && state(seen: 1) == .idle)
        turn.busy = true
        turn.stopped = true
        precondition(state() == .working)
        turn.busy = false
        precondition(turn.finished == 1 && state(front: true) == .stopped && state() == .stopped)
        turn.busy = true
        turn.busy = false
        precondition(turn.finished == 2 && state(seen: 1) == .finished)
    }

    /// The folders do not exist, so no shell or agent starts.
    @MainActor
    private static func checkStore() {
        let store = SessionStore()
        let a = Project(path: "/nonexistent/a", lastOpened: nil, isFavorite: false)
        let b = Project(path: "/nonexistent/b", lastOpened: nil, isFavorite: false)
        [a, b, a].forEach { store.open($0) }
        precondition(store.projects == [a, b] && store.selectedProject == a && store.isMissing(a))

        let tabs = (0..<3).map { _ in Session(terminalIn: a) }
        tabs.forEach(store.add)
        precondition(tabs[0].shell == nil && store.selected === tabs[2])
        store.select(tabs[1])
        store.select(path: b.path)
        precondition(store.selected == nil && store.tabs(of: b).isEmpty)
        store.select(path: a.path)
        precondition(store.selected === tabs[1])
        store.close(tabs[1])
        precondition(store.selected === tabs[2])
        store.close(tabs[2])
        precondition(store.selected === tabs[0])
        store.remove(a)
        precondition(store.projects == [b] && store.sessions.isEmpty && store.selectedProject == b)

        let chat = DeferredChat(project: a) { _ in preconditionFailure("started in a missing folder") }
        precondition(!chat.send("one") && !chat.send("two") && !chat.started)
        precondition(chat.items.map(\.text) == [a.missingText])
    }

    private static func checkDaysLog() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("new/days.txt")
        func day(_ day: Int, hour: Int) -> Date {
            Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 1, day: day, hour: hour))!
        }
        for date in [day(2, hour: 0), day(2, hour: 23), day(3, hour: 0)] { DaysLog.record(date, in: file) }
        precondition((try? String(contentsOf: file, encoding: .utf8)) == "2026-01-02\n2026-01-03\n")
        DaysLog.record(in: folder) // A folder cannot be written as a file; must not crash.
    }
}
