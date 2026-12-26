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
    }

    private static let limit = 200

    static func load(id: String, agent: AgentID) async -> Loaded {
        guard agent.isKnown else { return Loaded(unreadable: true) }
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
    /// tab states, project and tab selection, the saved state and the days log.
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
        MainActor.assumeIsolated {
            checkStore()
            checkSavedState()
        }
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

    /// In a temporary folder, with projects that do not exist, so nothing starts.
    @MainActor
    private static func checkSavedState() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        func write(_ text: String, _ name: String) { try! Data(text.utf8).write(to: folder.appendingPathComponent(name)) }
        func read(_ name: String) -> String? { try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8) }
        func files() -> [String] { try! FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() }
        let a = Project(path: "/nonexistent/a", lastOpened: nil, isFavorite: false)
        let b = Project(path: "/nonexistent/b", lastOpened: nil, isFavorite: false)

        // Everything comes back as it was written.
        let store = SessionStore(folder: folder)
        precondition(store.load().saved.tabs(with: []).isEmpty)
        [b, a].forEach { store.open($0) }
        let agent = AgentID(rawValue: "removed-account")
        func chat(_ id: String) -> DeferredChat {
            DeferredChat(restoring: id, project: a, unavailable: "no account") { _ in preconditionFailure("ran without its account") }
        }
        let started = Session(id: UUID(), agent: agent, project: a,
                              preference: LaunchPreference(model: "m", effort: "high"), chat: chat("c1"))
        let terminal = Session(terminalIn: a)
        [started, terminal].forEach(store.add)
        store.select(started)
        started.chatDraft = "half-written"
        store.save()
        let (saved, drafts, aside) = SessionStore(folder: folder).load()
        precondition(aside.isEmpty && saved.projects == [.init(path: b.path), .init(path: a.path, front: started.id)])
        precondition(saved.tabs(with: drafts) == [started.saved, terminal.saved] && saved.selectedProject == a.path)
        precondition(drafts == [SavedDraft(tab: started.saved, text: "half-written")])
        precondition(!read("sessions.json")!.contains("half-written"))

        // The fields that versions from before this file format read.
        let old = try! JSONSerialization.jsonObject(with: Data(read("sessions.json")!.utf8)) as! [String: Any]
        let entry = (old["sessions"] as! [[String: String]])
        precondition(entry == [["id": "c1", "agent": agent.rawValue, "project": a.path, "model": "m", "effort": "high"]])
        precondition(old["version"] as? Int == 1 && old["selected"] as? String == "c1")

        // A chat without its account keeps its text and does not run.
        started.chat!.restored(Loaded(items: [ChatItem(kind: .user, text: "hi")]))
        precondition(!started.chat!.send("x") && !started.chat!.ended && !started.usable)
        precondition(started.chat!.items.map(\.text) == ["hi", "no account"])
        precondition(AgentID(rawValue: "removed-account").label == "removed-account" && !agent.isKnown)

        let gone = chat("c9")
        gone.restored(Loaded(missing: true))
        precondition(!gone.ended && gone.items.last?.text == "no account")

        // A file from an older version, which knows started chats only. The
        // draft finds its chat again, and an unstarted tab returns with its text.
        write(#"{"version":1,"selected":"c1","sessions":[{"id":"c0","agent":"codex","project":"/x"},{"id":"c1","agent":"codex","project":"/x"}]}"#, "sessions.json")
        let unstarted = SavedTab(id: UUID(), project: b.path, agent: agent)
        let older = SessionStore(folder: folder).load().saved
        let tabs = older.tabs(with: drafts + [SavedDraft(tab: unstarted, text: "new")])
        precondition(older.selected == "c1" && tabs.map(\.conversation) == ["c0", "c1", nil])
        precondition(tabs[1].id == started.id && tabs[2] == unstarted)

        // Closing keeps the text for reopening; removing the project does not.
        store.close(started)
        store.close(terminal)
        precondition(store.draftCount(in: a) == 1 && store.draftCount(in: b) == 0)
        precondition(store.takeLastClosed()?.tab == terminal.saved)
        precondition(store.takeLastClosed() == drafts[0] && !store.canReopen)
        store.add(Session(terminalIn: a))
        store.close(store.selected!)
        store.remove(a)
        precondition(!store.canReopen)
        store.save()
        precondition(SessionStore(folder: folder).load().drafts.isEmpty)

        // A damaged file is renamed, unsent text with it.
        write("not json", "sessions.json")
        write("[]", "drafts.json")
        let damaged = SessionStore(folder: folder)
        let result = damaged.load()
        precondition(result.saved == SavedSessions() && result.aside.count == 2 && damaged.blockedFiles.isEmpty)
        precondition(read(result.aside[0]) == "not json" && read("sessions.json") == nil)
        damaged.save()
        precondition(read(result.aside[0]) == "not json" && read("sessions.json") != nil)

        // It is not overwritten when it cannot be renamed.
        write("still not json", "sessions.json")
        try! FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
        let stuck = SessionStore(folder: folder)
        precondition(stuck.load().aside.isEmpty && stuck.blockedFiles.count == 2)
        try! FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        stuck.open(a)
        stuck.add(Session(id: UUID(), agent: agent, project: a, preference: LaunchPreference(), chat: chat("c1")))
        stuck.selected!.chatDraft = "not saved"
        stuck.save()
        precondition(stuck.unsavedDrafts == 1 && store.unsavedDrafts == 0)
        precondition(read("sessions.json") == "still not json" && files().count == 4)

        checkFirstMessage(in: a)
    }

    /// A first message is unsent text until the agent answers.
    @MainActor
    private static func checkFirstMessage(in project: Project) {
        final class Fake: AgentChat {
            var items: [ChatItem] = [], approvals: [ApprovalRequest] = [], turn = TurnState()
            var ended = false, sessionID: String?, answered = false
            func send(_ text: String) -> Bool { true }
            func interrupt() {}
            func stop() {}
            func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {}
            func deny(_ request: ApprovalRequest) {}
        }
        let fake = Fake()
        let chat = DeferredChat(project: project) { _ in fake }
        try! chat.start("first")
        let tab = Session(id: UUID(), setup: ComposerModel(agent: nil, project: project), project: project, chat: chat)
        tab.chatDraft = "next"
        fake.sessionID = "c2"
        precondition(tab.unsent == "first\n\nnext" && tab.saved.conversation == nil)
        fake.answered = true
        precondition(tab.unsent == "next" && tab.saved.conversation == "c2")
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
