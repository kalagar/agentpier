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
    /// The output of a tool that ran when its turn ended.
    static let unfinished = "Stopped before finishing."

    static func load(id: String, agent: AgentID) async -> Loaded {
        guard agent.isKnown else { return Loaded(unreadable: true) }
        let codex = ExecutableLocator.find("codex")
        return await Task.detached(priority: .userInitiated) {
            var loaded = agent.provider == .claude
                ? claude(id: id, home: agent.claudeConfigDirectory)
                : self.codex(id: id, path: codex, environment: agent.processEnvironment)
            for index in loaded.items.indices where loaded.items[index].kind == .tool && loaded.items[index].output == nil {
                loaded.items[index].output = unfinished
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
    private static func isMissing(_ error: String) -> Bool {
        isGone(error) || ["not loaded", "not found"].contains { error.contains($0) }
    }

    static func parseCodex(_ thread: [String: Any]) -> Loaded {
        let turns = thread["turns"] as? [[String: Any]] ?? []
        let items = turns.flatMap { $0["items"] as? [[String: Any]] ?? [] }
            .compactMap { codexItem($0, done: $0["status"] as? String != "inProgress") }
        let name = [thread["name"], thread["preview"]].compactMap { $0 as? String }.first { !$0.isEmpty }
        return Loaded(items: items, name: name)
    }

    /// Shared by the live chat and saved conversations. Nil for what stays hidden.
    static func codexItem(_ item: [String: Any], done: Bool) -> ChatItem? {
        let id = item["id"] as? String, status = item["status"] as? String
        func text(_ kind: ChatItem.Kind, _ text: String?) -> ChatItem? {
            text.flatMap { $0.isEmpty ? nil : ChatItem(kind: kind, text: $0, toolID: id) }
        }
        func tool(_ name: String, _ input: [String: Any], output: String = "") -> ChatItem {
            let failed = status == "failed" || status == "declined" || (item["exitCode"] as? Int ?? 0) != 0
            return ChatItem(kind: .tool, text: "", toolID: id, toolName: name, input: input,
                            output: done ? output : nil, failed: done && failed)
        }
        switch item["type"] as? String {
        case "userMessage":
            let parts = item["content"] as? [[String: Any]] ?? []
            return text(.user, parts.compactMap { $0["text"] as? String }.joined(separator: "\n"))
        case "agentMessage":
            return text(.assistant, item["text"] as? String)
        case "commandExecution":
            return tool("Bash", ["command": item["command"] as? String ?? ""], output: item["aggregatedOutput"] as? String ?? "")
        case "fileChange":
            let changes = item["changes"] as? [[String: Any]] ?? []
            let paths = changes.compactMap { $0["path"] as? String }
            let lines = changes.map { change in
                "\((change["kind"] as? [String: Any])?["type"] as? String ?? "update") \(change["path"] as? String ?? "")"
            }
            return tool("Edit", ["file_path": paths.joined(separator: ", ")], output: lines.joined(separator: "\n"))
        case "mcpToolCall":
            return tool("\(item["server"] as? String ?? "mcp"):\(item["tool"] as? String ?? "tool")",
                        item["arguments"] as? [String: Any] ?? [:])
        case "webSearch":
            return tool("Search", ["query": item["query"] as? String ?? ""])
        default:
            return nil // Reasoning, plans and the like.
        }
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
    /// tab states, project and tab selection, the saved state, stopped chats, failed
    /// resumes, leftover agents and the days log.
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
        precondition(isMissing("invalid paginated history lineage for c1: missing source rollout") && !isMissing("Connection error."))
        checkTabs()
        checkDaysLog()
        MainActor.assumeIsolated {
            // First: it runs the main queue, where a composer would look for real models.
            checkAgentProcesses()
            checkStore()
            checkSavedState()
            checkStopped()
            checkWorkspace()
        }
        checkLeftovers()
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
            DeferredChat(restoring: id, agent: agent, project: a, unavailable: "no account") { _ in preconditionFailure("ran without its account") }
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

    private final class Fake: AgentChat {
        var items: [ChatItem] = [], approvals: [ApprovalRequest] = [], turn = TurnState()
        var ended = false, sessionID: String?, answered = false
        var onResumeFailed: ((ResumeFailure) -> Void)?
        var onReturned: ((_ texts: [String], _ accepted: Bool) -> Void)?
        var undelivered: [String] = []
        func send(_ text: String) -> Bool { true }
        func interrupt() {}
        func stop() {}
        func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {}
        func deny(_ request: ApprovalRequest) {}
    }

    /// The mark of a chat that the app closed on, and a conversation that is gone.
    @MainActor
    private static func checkStopped() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let agent = AgentID(rawValue: "codex")
        let past = Date(timeIntervalSince1970: 1_000_000)
        let store = SessionStore(folder: folder)
        store.open(project)
        func tab(_ fake: Fake, stopped: Date?) -> Session {
            let chat = DeferredChat(restoring: "c1", agent: agent, project: project, stopped: stopped) { _ in fake }
            let session = Session(id: UUID(), agent: agent, project: project, preference: LaunchPreference(), chat: chat)
            store.add(session)
            return session
        }
        func savedStop(_ session: Session) -> Date? {
            store.save()
            return SessionStore(folder: folder).load().saved.tabs!.first { $0.id == session.id }!.stopped
        }

        // Kept over restarts, and cleared by the next message.
        let fake = Fake()
        let session = tab(fake, stopped: past), chat = session.chat!
        chat.restored(Loaded(items: [ChatItem(kind: .user, text: "hi")]))
        precondition(chat.items.map(\.kind) == [.user, .stopped, .info] && chat.items[1].text.contains("while Codex was working"))
        precondition(store.state(of: session) == .stopped && store.urgentState(of: project) == .stopped && savedStop(session) == past)
        precondition(!chat.send(" ") && chat.stopped == past)
        precondition(chat.send("go") && chat.stopped == nil && savedStop(session) == nil && store.urgentState(of: project) == nil)
        precondition(chat.items.map(\.kind) == [.user, .stopped])

        // Now while it works; closing the tab is not a stop by the app.
        fake.turn.busy = true
        precondition(savedStop(session)! > past)
        store.close(session)
        precondition(store.takeLastClosed()!.tab.stopped == nil)

        // The conversation is gone when a message is sent.
        let failing = Fake()
        let lost = tab(failing, stopped: past)
        lost.chat!.restored(Loaded())
        precondition(lost.chat!.send("first"))
        lost.chatDraft = "newer"
        failing.ended = true
        failing.onResumeFailed!(ResumeFailure(reason: "gone", unsent: "first"))
        precondition(lost.chatDraft == "first\n\nnewer" && lost.chat!.ended && savedStop(lost) == past)
        precondition(lost.chat!.items.last!.kind == .gone && lost.chat!.items.last!.text == "gone")
        precondition(!lost.chat!.items.contains { $0.kind == .info })

        // Two messages before the failure keep the mark. Once the conversation
        // took a message, a later failure does not bring it back.
        for accepted in [false, true] {
            let fake = Fake()
            let chat = tab(fake, stopped: past).chat!
            chat.restored(Loaded())
            precondition(chat.send("one") && chat.send("two") && chat.stopped == nil)
            fake.onResumeFailed!(ResumeFailure(reason: "gone", unsent: "", acceptedBefore: accepted))
            precondition(chat.stopped == (accepted ? nil : past))
        }

        // The date shows only when it was not today.
        for (date, shown) in [(past, true), (Date(), false)] {
            let chat = tab(Fake(), stopped: date).chat!
            chat.restored(Loaded())
            let day = date.formatted(date: .abbreviated, time: .omitted)
            precondition(chat.items.first { $0.kind == .stopped }!.text.contains(day) == shown)
        }

        // Gone at the start. A missing folder is named instead, without the offer.
        let missing = tab(Fake(), stopped: nil).chat!
        missing.restored(Loaded(missing: true))
        precondition(missing.ended && missing.items.map(\.kind) == [.gone])
        let nowhere = Project(path: "/nonexistent/a", lastOpened: nil, isFavorite: false)
        let homeless = DeferredChat(restoring: "c2", agent: agent, project: nowhere, stopped: past) { _ in preconditionFailure("started in a missing folder") }
        homeless.restored(Loaded(missing: true))
        precondition(!homeless.ended && homeless.items.last!.text == nowhere.missingText
                     && !homeless.items.contains { [.gone, .info].contains($0.kind) })

        // An agent that could not be ended: no message, no offer, the text stays.
        let blocked = DeferredChat(restoring: "c3", agent: agent, project: project, stopped: past, unavailable: "still runs") { _ in
            preconditionFailure("ran beside a leftover agent")
        }
        blocked.restored(Loaded(missing: true))
        precondition(!blocked.send("x") && blocked.items.last!.text == "still runs")
        precondition(!blocked.items.contains { [.gone, .info].contains($0.kind) })

        // Messages come back while the tab goes on. The mark stays until the
        // conversation takes one.
        for accepted in [false, true] {
            let fake = Fake()
            let session = tab(fake, stopped: past), chat = session.chat!
            chat.restored(Loaded())
            precondition(chat.send("one") && chat.stopped == nil)
            session.chatDraft = "newer"
            fake.undelivered = ["one"]
            precondition(session.unsent == "one\n\nnewer") // What a crash would leave.
            fake.undelivered = []
            fake.onReturned!(["one"], accepted)
            precondition(session.chatDraft == "one\n\nnewer" && session.unsent == session.chatDraft)
            precondition(!chat.ended && chat.stopped == (accepted ? nil : past) && !chat.items.contains { $0.kind == .gone })
        }

        precondition(ResumeFailure.reason(in: "a warning\nNo conversation found with session ID: x\n")
                     == "No conversation found with session ID: x")
        precondition(ResumeFailure.reason(in: "API Error: Connection error.") == nil)
    }

    /// Records and failed resumes with real processes, but stubs for the agents.
    @MainActor
    private static func checkAgentProcesses() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let records = AgentRecords.folder, path = String(cString: getenv("PATH")), dotfiles = getenv("ZDOTDIR").map { String(cString: $0) }
        AgentRecords.folder = folder.appendingPathComponent("agents")
        setenv("PATH", "\(folder.path):\(path)", 1)
        setenv("ZDOTDIR", folder.path, 1) // The login shell reads no profile of the user.
        defer {
            AgentRecords.folder = records
            setenv("PATH", path, 1)
            if let dotfiles { setenv("ZDOTDIR", dotfiles, 1) } else { unsetenv("ZDOTDIR") }
            try? FileManager.default.removeItem(at: folder)
        }
        func wait(until done: () -> Bool) {
            let end = Date().addingTimeInterval(10)
            while !done() {
                precondition(Date() < end, "timed out")
                RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
            }
        }
        func recorded() -> [UUID] {
            ((try? FileManager.default.contentsOfDirectory(atPath: AgentRecords.folder.path)) ?? []).map {
                let record: AgentRecord? = try! StateFile($0, in: AgentRecords.folder).load()
                return record!.tab
            }
        }
        /// Never the real agent.
        func stub(_ name: String, _ script: String) {
            let file = folder.appendingPathComponent(name)
            // Atomic, because a shell may still read the old one.
            try! Data("#!/bin/sh\n\(script)\n".utf8).write(to: file, options: .atomic)
            try! FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
            precondition(ExecutableLocator.find(name) == file.path)
        }

        // A record from the start of the process to its end.
        let process = Process(), tab = UUID()
        process.executableURL = URL(fileURLWithPath: "/bin/sleep")
        process.arguments = ["0.3"]
        try! AgentRecords.run(process, tab: tab)
        precondition(recorded() == [tab])
        wait { recorded().isEmpty }

        /// Starts a chat on a stub, sends two messages and waits for the end.
        func claude(_ script: String) -> (failure: ResumeFailure?, items: [ChatItem]) {
            stub("claude", script)
            let chat = ClaudeChat(agent: AgentID(rawValue: "claude-personal"), directory: folder.path, arguments: [],
                                  prompt: "first", tab: tab, resuming: "c1")
            var failure: ResumeFailure?
            chat.onResumeFailed = { failure = $0 }
            _ = chat.send("second")
            wait { !chat.busy && chat.ended && recorded().isEmpty }
            return (failure, chat.items)
        }

        // The answer of Claude 2.1.358.
        let gone = claude(#"echo '{"type":"result","is_error":true,"errors":["No conversation found with session ID: c1"]}'; exit 1"#)
        precondition(gone.failure?.reason == "No conversation found with session ID: c1")
        precondition(gone.failure?.unsent == "first\n\nsecond" && !gone.items.contains { $0.kind == .user })

        // The conversation still exists after a connection error.
        let offline = claude(#"echo '{"type":"result","is_error":true,"result":"API Error: Connection error."}'; exit 1"#)
        precondition(offline.failure == nil && offline.items.first?.text == "first")

        checkSuggestions(in: folder, stub: { stub("claude", $0) }, wait: wait)
        checkCodex(in: folder, stub: { stub("codex", $0) }, wait: wait, running: { !recorded().isEmpty })
    }

    /// Claude's suggested next message, from the process to the chat field.
    @MainActor
    private static func checkSuggestions(in folder: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void) {
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let agent = AgentID(rawValue: "claude-personal"), days = DaysLog.fileURL
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        defer { DaysLog.fileURL = days }
        /// Each `step` waits for the test to go on, then prints the messages.
        func start(_ steps: [[String]], last: String = "") -> (session: Session, go: () -> Void) {
            let gate = folder.appendingPathComponent(UUID().uuidString).path
            stub(#"case "$*" in *"--prompt-suggestions true"*) ;; *) exit 1;; esac"# + "\n"
                 + steps.enumerated().map { index, lines in
                     "while [ ! -e '\(gate).\(index)' ]; do sleep 0.02; done\n" + lines.map { "echo '\($0)'" }.joined(separator: "\n")
                 }.joined(separator: "\n") + "\n" + last)
            let chat = DeferredChat(project: project) {
                ClaudeChat(agent: agent, directory: folder.path, arguments: [], prompt: $0, tab: UUID())
            }
            let session = Session(id: UUID(), agent: agent, project: project, preference: LaunchPreference(), chat: chat)
            precondition(chat.send("one"))
            var step = 0
            return (session, { FileManager.default.createFile(atPath: "\(gate).\(step)", contents: nil); step += 1 })
        }
        let begin = #"{"type":"system","subtype":"init","session_id":"s"}"#, end = #"{"type":"result"}"#
        func idea(_ text: String) -> String { #"{"type":"prompt_suggestion","suggestion":"\#(text)"}"# }
        /// Shows that the messages before it were handled.
        func mark(_ text: String) -> String { #"{"type":"assistant","message":{"content":[{"type":"text","text":"\#(text)"}]}}"# }
        func waitFor(_ text: String, in session: Session) { wait { session.chat!.items.contains { $0.text == text } } }

        // Shown, then gone for good when text is entered. Gone at the end.
        var (tab, go) = start([[begin, end, idea("a")], [idea("b")], []])
        go(); wait { tab.suggestion == "a" }
        precondition(tab.chatDraft.isEmpty && !tab.hasDraft && tab.unsent == "one")
        precondition(!tab.chat!.send(tab.chatDraft) && tab.suggestion == "a")
        tab.chatDraft = "x"
        tab.chatDraft = ""
        precondition(tab.suggestion == nil)
        go(); wait { tab.suggestion == "b" }
        go(); wait { tab.chat!.ended }
        precondition(tab.suggestion == nil && tab.chatDraft.isEmpty)

        // Gone with the output, although a child process keeps the errors open.
        (tab, go) = start([[begin, end, idea("a")], []], last: "sleep 1 >/dev/null &")
        go(); wait { tab.suggestion == "a" }
        go(); wait { tab.suggestion == nil }
        precondition(!tab.chat!.ended)
        wait { tab.chat!.ended }

        // Dropped while the field holds text.
        (tab, go) = start([[begin, end], [idea("a"), mark("seen")]])
        go(); wait { !tab.busy }
        tab.chatDraft = "x"
        go(); waitFor("seen", in: tab)
        precondition(tab.chatDraft == "x" && tab.suggestion == nil)
        tab.chatDraft = ""
        precondition(tab.suggestion == nil)
        wait { tab.chat!.ended }

        // Dropped after the next message was sent, also when that turn ends.
        (tab, go) = start([[begin, end], [idea("late"), begin, mark("seen"), end, mark("done")], []])
        go(); wait { !tab.busy }
        precondition(tab.chat!.send("two"))
        go(); waitFor("done", in: tab)
        precondition(!tab.busy && tab.suggestion == nil)
        go(); wait { tab.chat!.ended }

        // Two turns in a row: only the last one's suggestion shows.
        (tab, go) = start([[begin, end, idea("first"), mark("between")], [begin, end, idea("second")], []])
        precondition(tab.chat!.send("two"))
        go(); waitFor("between", in: tab)
        precondition(!tab.busy && tab.suggestion == nil)
        go(); wait { tab.suggestion == "second" }
        go(); wait { tab.chat!.ended }
    }

    /// `CodexChat` with stubs that speak the interface of codex-cli 0.180.0.
    @MainActor
    private static func checkCodex(in folder: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void, running: @escaping () -> Bool) {
        let log = folder.appendingPathComponent("log")
        /// What Codex received since the last stub.
        func received() -> [[String: Any]] {
            ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n")
                .compactMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }
        }
        func parameters(_ method: String) -> [[String: Any]] {
            received().filter { $0["method"] as? String == method }.map { $0["params"] as! [String: Any] }
        }
        /// `ask` waits for a request, or ends with the input. `message` is the
        /// client's id of the last message.
        func codex(_ script: String) {
            try? FileManager.default.removeItem(at: log)
            stub(#"""
            log='\#(log.path)'
            ask() {
              while IFS= read -r line; do
                printf '%s\n' "$line" >> "$log"
                case $line in *'"method":"'$1'"'*)
                  id=$(printf '%s' "$line" | sed 's/.*"id":\([0-9]*\).*/\1/')
                  case $line in *clientUserMessageId*) message=$(printf '%s' "$line" | sed 's/.*"clientUserMessageId":"\([^"]*\)".*/\1/');; esac
                  return;;
                esac
              done
              exit 0
            }
            opened() { reply "{\"thread\":{\"id\":\"c1\"},\"approvalPolicy\":\"${2:-on-request}\",\"approvalsReviewer\":\"${1:-user}\",\"sandbox\":{\"type\":\"${3:-workspaceWrite}\"}}"; }
            request() { printf '{"id":%s,"method":"%s","params":{"threadId":"%s","turnId":"%s",%s}}\n' "$1" "$2" "${4:-c1}" "${5:-t1}" "$3"; }
            command() { request "$1" item/commandExecution/requestApproval "\"kind\":\"command\",\"itemId\":\"i\",\"command\":\"$2\",\"cwd\":\"/x\"" $3 $4; }
            question() { for step in started completed; do item $step "{\"type\":\"agentMessage\",\"id\":\"$1\",\"text\":\"Tea or coffee?\\n- Tea\\n- Coffee\",\"questions\":[{\"title\":\"Tea or coffee?\",\"options\":[\"Tea\",\"Coffee\"]}]}"; done; }
            answered() { while IFS= read -r line; do printf '%s\n' "$line" >> "$log"; case $line in *'"id":'$1[,}]*) return;; esac; done; exit 0; }
            reply() { printf '{"id":%s,"result":%s}\n' "$id" "$1"; }
            refuse() { printf '{"id":%s,"error":{"code":-32600,"message":"%s"}}\n' "$id" "$1"; }
            tell() { printf '{"method":"%s","params":{"threadId":"%s",%s}}\n' "$1" "${3:-c1}" "$2"; }
            text() { tell item/agentMessage/delta "\"itemId\":\"$1\",\"delta\":\"$2\""; }
            item() { tell "item/$1" "\"item\":$2"; }
            took() { item completed "{\"type\":\"userMessage\",\"id\":\"u\",\"clientId\":\"$message\",\"content\":[]}"; }
            begin() { tell turn/started "\"turn\":{\"id\":\"$1\",\"status\":\"inProgress\"}"; }
            finish() { tell turn/completed "\"turn\":{\"id\":\"$1\",\"status\":\"${2:-completed}\",\"error\":${3:-null}}"; }
            open() { ask initialize; reply '{}'; ask "thread??${1:-resume}"; opened; }
            turn() { ask 'turn??start'; reply "{\"turn\":{\"id\":\"$1\"}}"; begin "$1"; took; }
            \#(script)
            """#)
        }
        var returned: [String] = [], accepted: Bool?, failure: ResumeFailure?
        func start(_ prompt: String = "one", resuming id: String? = "c1") -> CodexChat {
            (returned, accepted, failure) = ([], nil, nil)
            let chat = CodexChat(agent: AgentID(rawValue: "codex"), directory: folder.path, model: "m", effort: "high",
                                 prompt: prompt, tab: UUID(), resuming: id)
            chat.onReturned = { returned += $0; accepted = $1 }
            chat.onResumeFailed = { failure = $0 }
            return chat
        }
        func end(_ chat: CodexChat) {
            chat.stop()
            wait { !running() }
        }
        func texts(_ chat: CodexChat) -> [String] { chat.items.map(\.text) }

        // A new conversation: every kind of item, in order, and nothing twice.
        codex(#"""
        open start; turn t1
        tell warning '"message":"hidden"'; tell future/message '"x":1'; echo 'not json'
        item started '{"type":"agentMessage","id":"a","text":""}'; text a Fir; text a 'st te'
        tell item/agentMessage/delta '"itemId":"z","delta":"hidden"' c2
        tell turn/completed '"turn":{"id":"s1","status":"completed"}' c2
        item completed '{"type":"agentMessage","id":"a","text":"First text"}'
        item started '{"type":"commandExecution","id":"b","command":"ls","status":"inProgress"}'
        item completed '{"type":"commandExecution","id":"b","command":"ls","status":"failed","exitCode":1,"aggregatedOutput":"boom"}'
        item started '{"type":"fileChange","id":"c","changes":[],"status":"inProgress"}'
        item completed '{"type":"fileChange","id":"c","changes":[{"path":"a.swift","kind":{"type":"add"}}],"status":"completed"}'
        item completed '{"type":"fileChange","id":"d","changes":[{"path":"b.swift","kind":{"type":"update"}}],"status":"declined"}'
        item completed '{"type":"mcpToolCall","id":"e","server":"s","tool":"t","arguments":{},"status":"failed"}'
        item started '{"type":"webSearch","id":"f","query":""}'; item completed '{"type":"webSearch","id":"f","query":"plum"}'
        item completed '{"type":"futureItem","id":"g"}'; item completed '{"type":"reasoning","id":"h"}'
        text i Sec; item completed '{"type":"agentMessage","id":"i","text":"Second text"}'
        finish t1; ask never
        """#)
        var chat = start(resuming: nil)
        wait { !chat.busy }
        let shown = chat.items.map { $0.kind == .tool ? "\($0.toolName) \($0.output ?? "nil") \($0.failed)" : $0.text }
        precondition(shown == ["one", "First text", "Bash boom true", "Edit add a.swift false", "Edit update b.swift true",
                               "s:t  true", "Search  false", "Second text"])
        precondition(chat.items[6].input["query"] as? String == "plum")
        precondition(chat.answered && chat.sessionID == "c1" && chat.turn.finished == 1 && !chat.turn.stopped)
        precondition(chat.undelivered.isEmpty && accepted == nil && running())
        // The folder would change `config.toml`; see `startThread`.
        let opened = parameters("thread/start")[0]
        let limits = ["approvalPolicy": "on-request", "approvalsReviewer": "user", "sandbox": "workspace-write"]
        precondition(opened as? [String: String] == limits)
        let sent = parameters("turn/start")[0]
        precondition(sent["model"] as? String == "m" && sent["effort"] as? String == "high" && sent["threadId"] as? String == "c1")
        end(chat)

        // Messages from before the conversation is open wait, in order. The
        // second joins the turn.
        codex(#"""
        open; turn t1; text a A; ask 'turn??start'; reply '{"turn":{"id":"t1"}}'; took; text b B
        finish t1; ask never
        """#)
        chat = start()
        precondition(chat.send("two") && texts(chat) == ["one", "two"] && chat.undelivered == ["one", "two"])
        wait { !chat.busy }
        precondition(texts(chat) == ["one", "two", "A", "B"] && chat.turn.finished == 1 && chat.undelivered.isEmpty)
        let resumed = parameters("thread/resume")[0]
        precondition(resumed["threadId"] as? String == "c1" && resumed["cwd"] as? String == folder.path
                     && limits.allSatisfy { resumed[$0.key] as? String == $0.value })
        end(chat)

        // The turn ends just before the second message arrives. The third one's
        // reply comes after its turn.
        codex(#"""
        open; turn t1; text a A; ask 'turn??start'; finish t1; reply '{"turn":{"id":"t2"}}'; begin t2; took; text b B; finish t2
        ask 'turn??start'; begin t3; took; text c C; finish t3; reply '{"turn":{"id":"t3"}}'; ask never
        """#)
        chat = start()
        wait { chat.items.count == 2 }
        precondition(chat.busy && chat.send("two"))
        wait { !chat.busy }
        precondition(texts(chat) == ["one", "A", "two", "B"] && chat.turn.finished == 1 && accepted == nil)
        precondition(chat.send("three"))
        wait { !chat.busy }
        precondition(texts(chat).suffix(2) == ["three", "C"] && chat.turn.finished == 2 && accepted == nil)
        end(chat)

        // Refused, while the turn goes on.
        codex("open; turn t1; text a A; ask 'turn??start'; refuse 'too much'; text a B; ask 'turn??start'; took; reply '{\"turn\":{\"id\":\"t1\"}}'; finish t1; ask never")
        chat = start()
        wait { chat.items.count == 2 }
        precondition(chat.send("two"))
        wait { texts(chat) == ["one", "AB", "too much"] }
        precondition(chat.busy && returned == ["two"] && accepted == true && chat.items[2].kind == .notice)
        precondition(chat.send("three"))
        wait { !chat.busy }
        precondition(chat.turn.finished == 1 && returned == ["two"])
        end(chat)

        // Stop during a command. The old answer does not go on, and the next
        // message, sent at once, continues the conversation in a new process.
        codex(#"""
        open; turn t1; text a A; item started '{"type":"commandExecution","id":"b","command":"sleep","status":"inProgress"}'
        ask 'turn??interrupt'; reply '{}'; finish t1 interrupted; text a late; ask never
        """#)
        chat = start()
        wait { chat.items.count == 3 }
        chat.interrupt()
        precondition(chat.busy)
        wait { !chat.busy }
        precondition(chat.turn.stopped && chat.turn.finished == 0 && texts(chat) == ["one", "A", ""])
        precondition(chat.items[2].output == unfinished && chat.items[2].failed && accepted == nil && !chat.ended)
        precondition(parameters("turn/interrupt")[0]["turnId"] as? String == "t1")
        codex("open; turn t2; text c C; finish t2; ask never")
        precondition(chat.send("two") && chat.busy && !chat.turn.stopped)
        wait { !chat.busy }
        precondition(texts(chat) == ["one", "A", "", "two", "C"] && chat.turn.finished == 1)
        precondition(parameters("thread/resume")[0]["threadId"] as? String == "c1")
        end(chat)

        // Stop at the moment the answer ends, then a message.
        codex("open; turn t1; text a A; ask 'turn??interrupt'; finish t1; refuse 'no active turn to interrupt'; ask never")
        chat = start()
        wait { chat.items.count == 2 }
        chat.interrupt()
        wait { !chat.busy }
        precondition(texts(chat) == ["one", "A"] && chat.turn.stopped)
        codex("open; turn t2; finish t2; ask never")
        precondition(chat.send("two"))
        wait { !chat.busy }
        precondition(texts(chat) == ["one", "A", "two"] && accepted == nil)
        end(chat)

        // Codex does not react to Stop, and had not got to the second message.
        // A third one, sent after Stop, goes to the next process.
        codex("open; turn t1; text a A; ask 'turn??start'; reply '{\"turn\":{\"id\":\"t1\"}}'; ask never")
        chat = start()
        wait { chat.items.count == 2 }
        precondition(chat.send("two"))
        wait { parameters("turn/start").count == 2 }
        let pressed = Date()
        chat.interrupt()
        precondition(chat.send("three") && chat.busy)
        codex("open; turn t2; text c C; finish t2; ask never")
        wait { returned == ["two"] }
        precondition(Date().timeIntervalSince(pressed) < 2 && accepted == true)
        wait { !chat.busy }
        precondition(texts(chat) == ["one", "A", "three", "C"] && returned == ["two"])
        end(chat)

        // Stop before Codex took the message: it comes back. The conversation
        // was never saved, so the next message starts a new one.
        codex("open start; ask 'turn??start'; reply '{\"turn\":{\"id\":\"t1\"}}'; ask never")
        chat = start(resuming: nil)
        wait { !parameters("turn/start").isEmpty }
        chat.interrupt()
        wait { !chat.busy }
        precondition(returned == ["one"] && chat.items.isEmpty && chat.turn.stopped)
        codex(#"""
        ask initialize; reply '{}'; ask 'thread??resume'; refuse 'no rollout found for thread id c1'
        ask 'thread??start'; opened; turn t2; text a A; finish t2; ask never
        """#)
        precondition(chat.send("two"))
        wait { !chat.busy }
        precondition(texts(chat) == ["two", "A"] && failure == nil && !chat.ended)
        end(chat)

        // The same from a conversation that was saved: it is gone.
        codex("ask initialize; reply '{}'; ask 'thread??resume'; refuse 'no rollout found for thread id c1'; ask never")
        chat = start()
        precondition(chat.send("two"))
        wait { !chat.busy && !running() }
        precondition(failure?.reason == "no rollout found for thread id c1" && failure?.unsent == "one\n\ntwo")
        precondition(failure?.acceptedBefore == false && chat.ended && chat.items.isEmpty && accepted == nil)

        // Other errors do not end the tab, also when something else is missing.
        let other = "Model provider `x` not found"
        let refusing = "ask initialize; reply '{}'; ask 'thread??resume'; refuse '\(other)'; ask never"
        codex(refusing)
        chat = start()
        wait { !chat.busy && !running() }
        precondition(failure == nil && !chat.ended && returned == ["one"] && accepted == false && texts(chat) == [other])

        // Nor do they start a new conversation in place of one that was not saved yet.
        codex("open start; turn t1; ask 'turn??interrupt'; reply '{}'; finish t1 interrupted; ask never")
        chat = start(resuming: nil)
        wait { chat.undelivered.isEmpty }
        chat.interrupt()
        wait { !chat.busy && !running() }
        codex(refusing)
        precondition(chat.send("two"))
        wait { !chat.busy && !running() }
        precondition(parameters("thread/start").isEmpty && failure == nil && !chat.ended)
        precondition(returned == ["two"] && texts(chat) == ["one", other])

        // The turn ends early, and only then comes the reply that the second
        // message had joined it.
        for stop in [false, true] {
            codex("""
            open; turn t1; text a A; ask 'turn??start'; second=$id; \(stop ? "ask 'turn??interrupt'; finish t1 interrupted" : "finish t1 failed '{\"message\":\"offline\"}'")
            id=$second; reply '{"turn":{"id":"t1"}}'; ask never
            """)
            chat = start()
            wait { chat.items.count == 2 }
            precondition(chat.send("two"))
            if stop {
                wait { parameters("turn/start").count == 2 }
                chat.interrupt()
            }
            wait { !chat.busy }
            precondition(returned == ["two"] && chat.undelivered.isEmpty && !chat.ended)
            precondition(texts(chat) == (stop ? ["one", "A"] : ["one", "A", "offline"]))
            end(chat)
        }

        // Codex ends during a turn, with a reason and without. It starts again
        // for the next message.
        for reason in ["", "made-up reason"] {
            codex("echo 'old noise' >&2; open; turn t1; sleep 0.1; text a A; ask 'turn??start'; printf '\\033[2m2026-01-02T03:04:05Z\\033[0m ERROR a log line\\n' >&2; \(reason.isEmpty ? "" : "echo '\(reason)' >&2;") exit 1")
            chat = start()
            wait { chat.items.count == 2 }
            precondition(chat.send("two"))
            wait { !chat.busy && !running() }
            precondition(texts(chat) == ["one", "A", reason.isEmpty ? "Codex stopped before finishing." : reason])
            precondition(chat.turn.stopped && !chat.ended && returned == ["two"] && accepted == true)
            codex("open; turn t2; text c C; finish t2; ask never")
            precondition(chat.send("three"))
            wait { !chat.busy }
            precondition(texts(chat).suffix(2) == ["three", "C"])
            precondition(limits.allSatisfy { parameters("thread/resume")[0][$0.key] as? String == $0.value })
            end(chat)
        }

        // It cannot start, or does not answer.
        codex("exec 1>&-; sleep 0.2; echo 'command not found: codex' >&2; exit 127")
        chat = start()
        wait { !chat.busy && !running() }
        precondition(texts(chat) == ["command not found: codex"] && returned == ["one"] && accepted == false && !chat.ended)
        let timeout = CodexChat.replyTimeout
        CodexChat.replyTimeout = .milliseconds(300)
        codex("ask never")
        chat = start()
        wait { !chat.busy && !running() }
        CodexChat.replyTimeout = timeout
        precondition(texts(chat) == ["Codex did not answer."] && returned == ["one"] && !chat.ended && failure == nil)

        // No answer to a second message: the running turn goes on past the
        // limit, and the message comes back after it.
        codex("open; turn t1; text a A; ask 'turn??start'; sleep 1; text a B; finish t1; ask never")
        chat = start()
        wait { chat.items.count == 2 }
        CodexChat.replyTimeout = .milliseconds(300)
        precondition(chat.send("two"))
        wait { !chat.busy && !running() }
        CodexChat.replyTimeout = timeout
        precondition(texts(chat) == ["one", "AB", "Codex did not answer."] && returned == ["two"] && !chat.ended)
        let nowhere = CodexChat(agent: AgentID(rawValue: "codex"), directory: "/nonexistent/a", model: nil, effort: nil,
                                prompt: "one", tab: UUID())
        nowhere.onReturned = { returned = $0; accepted = $1 }
        returned = []
        wait { !nowhere.busy }
        precondition(returned == ["one"] && nowhere.items.count == 1 && nowhere.items[0].text.hasPrefix("Could not start Codex"))

        // One notice for all retries of a turn; the next turn works.
        codex(#"""
        open; turn t1; for n in 1 2 3; do tell error "\"turnId\":\"t1\",\"willRetry\":true,\"error\":{\"message\":\"Reconnecting... $n/3\"}"; done
        tell error '"turnId":"t1","willRetry":false,"error":{"message":"offline"}'; finish t1 failed '{"message":"offline"}'
        turn t2; finish t2 failed '{"message":"signed out"}'; turn t3; finish t3; ask never
        """#)
        chat = start()
        for message in ["two", "three"] {
            wait { !chat.busy }
            precondition(chat.send(message))
        }
        wait { !chat.busy }
        precondition(texts(chat) == ["one", "offline", "two", "signed out", "three"] && accepted == nil)
        end(chat)

        // Another reviewer, approval policy or sandbox: no turn, and the message comes back.
        for (step, wrong) in ["start", "resume"].flatMap({ step in
            ["auto_review", "user never", "user on-request dangerFullAccess"].map { (step, $0) }
        }) {
            codex("ask initialize; reply '{}'; ask 'thread??\(step)'; opened \(wrong); ask never")
            chat = start(resuming: step == "start" ? nil : "c1")
            wait { !chat.busy && !running() }
            precondition(parameters("turn/start").isEmpty && returned == ["one"] && !chat.ended && chat.items.count == 1)
            precondition(chat.items[0].kind == .notice && chat.items[0].text.contains(wrong.split(separator: " ").last!))
        }

        /// AgentPier's reply to a request from Codex, whose number is unchanged.
        func answer(_ number: NSObject) -> [String: Any]? {
            received().last { $0["method"] == nil && $0["id"] as? NSObject == number }
        }
        func result(_ number: NSObject) -> NSDictionary? { answer(number)?["result"] as? NSDictionary }
        func boxes(_ card: ApprovalRequest?) -> [String] { card?.blocks.map { $0.label.isEmpty ? $0.text : "\($0.label): \($0.text)" } ?? [] }

        // Every kind of request, all open at once, with each button.
        let allowed: [NSDictionary] = [
            ["decision": "accept"], ["decision": "accept"], ["decision": "accept"], ["decision": "accept"],
            ["permissions": ["network": ["enabled": true],
                             "fileSystem": ["read": NSNull(), "write": ["/plum"], "globScanMaxDepth": 3, "entries": [
                                ["path": ["type": "path", "path": "/plum"], "access": "write"],
                                ["path": ["type": "glob_pattern", "pattern": "/fig/*"], "access": "read"],
                                ["path": ["type": "special", "value": ["kind": "root"]], "access": "read"]]]], "scope": "turn"],
            ["action": "accept", "content": [:] as [String: Any], "_meta": NSNull()],
            ["action": "accept", "content": [:] as [String: Any], "_meta": NSNull()],
        ]
        let form = "mcpServer/elicitation/request"
        for button in ["Allow", "Always Allow", "Deny"] {
            codex(#"""
            open; turn t1; word=$(printf '%05995d' 0)
            request 0 item/commandExecution/requestApproval '"kind":"command","itemId":"i","command":"'$word' plum","cwd":"/x","reason":"Needs it","availableDecisions":["accept",{"acceptWithExecpolicyAmendment":{"execpolicy_amendment":["a"]}},"cancel"]'
            request '"w"' item/commandExecution/requestApproval '"kind":"writeStdin","itemId":"i","approvalId":"a","command":"write_stdin 1 plum","cwd":"/x","availableDecisions":["accept","cancel"]'
            request 2 item/commandExecution/requestApproval '"itemId":"i","command":"ls","cwd":"/x","networkApprovalContext":{"host":"plum.example","protocol":"https"},"additionalPermissions":{"network":null,"fileSystem":{"read":["/fig"],"write":null}},"availableDecisions":["accept","decline","cancel"]'
            item started '{"type":"fileChange","id":"f","status":"inProgress","changes":[{"path":"/x/a","kind":{"type":"add"},"diff":"old"}]}'
            request 3 item/fileChange/requestApproval '"itemId":"f","reason":null,"grantRoot":"/x"'
            tell item/fileChange/patchUpdated '"turnId":"t1","itemId":"f","changes":[{"path":"/x/a","kind":{"type":"add"},"diff":"new"},{"path":"/x/b","kind":{"type":"delete"},"diff":"gone"},{"path":"/x/c","kind":{"type":"update","move_path":"/x/d"},"diff":"moved"},{"path":"/x/e","kind":{"type":"update","move_path":null},"diff":"+1"}]'
            request 4 item/permissions/requestApproval '"itemId":"i","cwd":"/x","reason":"For now","permissions":{"network":{"enabled":true},"fileSystem":{"read":null,"write":["/plum"],"globScanMaxDepth":3,"entries":[{"path":{"type":"path","path":"/plum"},"access":"write"},{"path":{"type":"glob_pattern","pattern":"/fig/*"},"access":"read"},{"path":{"type":"special","value":{"kind":"root"}},"access":"read"}]}}'
            request 5 mcpServer/elicitation/request '"serverName":"plum","mode":"form","_meta":{"codex_approval_kind":"mcp_tool_call","persist":["session","always"],"tool_name":"water_plants","tool_params":{"liters":2}},"message":"Run it?","requestedSchema":{"type":"object","properties":{}}'
            request 6 mcpServer/elicitation/request '"serverName":"plum","mode":"form","_meta":null,"message":"Water now?","requestedSchema":{"type":"object","properties":{}}'
            text a A; answered 6; finish t1; ask never
            """#)
            chat = start()
            wait { texts(chat).contains("A") }
            let cards = chat.approvals
            precondition(cards.map(\.title) == [
                "Allow Codex to run this command?", "Allow Codex to type this into a running command?", "Allow Codex to run this command?",
                "Allow Codex to change these files?", "Allow Codex to have more access for this turn?",
                "Allow Codex to use plum: water_plants?", "Allow Codex to use plum?"])
            precondition(cards.map(\.reason) == ["Needs it", "", "", "", "For now", "Run it?", "Water now?"])
            precondition(cards.map(\.folder) == ["/x", "/x", "/x", "", "/x", "", ""])
            precondition(cards.map(\.suggestions.isEmpty) == [false, true, true, true, true, true, true])
            precondition(boxes(cards[0])[0].count == 6000 && boxes(cards[0])[0].showingHidden.inParts.joined().hasSuffix(" plum"))
            precondition(boxes(cards[1]) == ["write_stdin 1 plum"])
            precondition(boxes(cards[2]) == ["ls", "Network: plum.example (https)", "Read: /fig"])
            precondition(boxes(cards[3]) == ["Add /x/a: new", "Delete /x/b: gone", "Move /x/c to /x/d: moved", "Change /x/e: +1",
                                             "Write to this whole folder, possibly until this Codex session ends: /x"])
            precondition(boxes(cards[4]) == ["Network: Any address", "Read: /fig/* (pattern)\n/ (the whole Mac)", "Read and write: /plum",
                                             "Patterns: Up to 3 folders deep"])
            precondition(boxes(cards[5]) == ["Inputs: {\n  \"liters\" : 2\n}"] && boxes(cards[6]).isEmpty)
            precondition(received().allSatisfy { $0["method"] != nil }) // Nothing is allowed by itself.
            // The second one first: each answer goes to its own request.
            for index in [1, 0, 2, 3, 4, 5, 6] {
                if button == "Deny" { chat.deny(cards[index]) } else { chat.allow(cards[index], always: button != "Allow", answers: nil) }
                precondition(!chat.approvals.contains { $0.id == cards[index].id })
            }
            chat.allow(cards[0], always: false, answers: nil) // Too late.
            wait { !chat.busy }
            let numbers: [NSObject] = [0 as NSNumber, "w" as NSString] + (2...6).map { $0 as NSNumber }
            var expected = allowed
            if button == "Always Allow" { expected[0] = ["decision": "acceptForSession"] }
            if button == "Deny" {
                expected = Array(repeating: ["decision": "decline"], count: 4) + [["permissions": [:] as [String: Any], "scope": "turn"]]
                    + Array(repeating: ["action": "decline", "content": NSNull(), "_meta": NSNull()], count: 2)
            }
            precondition(zip(numbers, expected).allSatisfy { result($0) == $1 })
            precondition(received().filter { $0["method"] == nil }.count == numbers.count)
            end(chat)
        }

        // What cannot be shown is refused, and the turn goes on.
        let approve = "item/commandExecution/requestApproval", access = "item/permissions/requestApproval"
        let no = #"{"decision":"decline"}"#, nothing = #"{"permissions":{},"scope":"turn"}"#
        let declined = #"{"action":"decline","content":null,"_meta":null}"#
        let refused: [(method: String, params: String, reply: String?, notice: String)] = [
            (approve, #""itemId":"i","cwd":"/x""#, no, "a command"),
            (approve, #""itemId":"i","cwd":"/x","kind":"future","command":"ls""#, no, "a command"),
            (approve, #""itemId":"i","cwd":"/x","command":"ls","additionalPermissions":{"future":true}"#, no, "a command"),
            (approve, #""itemId":"i","cwd":"/x","command":"ls","networkApprovalContext":{}"#, no, "a command"),
            ("item/fileChange/requestApproval", #""itemId":"missing""#, no, "a file change"),
            (access, #""cwd":"/x","permissions":{"network":null,"fileSystem":{"entries":[{"path":{"type":"special","value":{"kind":"unknown","path":"p"}},"access":"read"}]}}"#, nothing, "more access"),
            (access, #""cwd":"/x","permissions":{"network":{"enabled":true},"camera":true}"#, nothing, "more access"),
            (access, #""cwd":"/x","permissions":{}"#, nothing, "more access"),
            (form, #""serverName":"plum","mode":"form","_meta":null,"message":"?","requestedSchema":{"type":"object","properties":{"liters":{"type":"number"}}}"#, declined, "a form from plum"),
            (form, #""serverName":"plum","mode":"openaiForm","_meta":null,"message":"?","requestedSchema":{}"#, declined, "a form from plum"),
            (form, #""serverName":"plum","mode":"url","_meta":null,"message":"?","url":"https://plum.example","elicitationId":"e""#, declined, "a website for plum: https://plum.example"),
            (form, #""serverName":"plum","mode":"form","_meta":{"codex_approval_kind":"future"},"message":"?","requestedSchema":{"type":"object","properties":{}}"#, declined, "a request from plum"),
            ("item/tool/requestUserInput", #""itemId":"i","questions":[{"id":"q","header":"","question":"Password?","isOther":true,"isSecret":true,"options":null}]"#, nil, "a secret"),
            ("account/chatgptAuthTokens/refresh", #""reason":"unauthorized""#, nil, "the sign-in"),
            ("future/request", #""x":1"#, nil, "future/request"),
        ]
        codex("open; turn t1\n" + refused.enumerated().map { "request \(100 + $0.offset) \($0.element.method) '\($0.element.params)'" }.joined(separator: "\n")
              + "\nanswered \(99 + refused.count); text a A; finish t1; ask never")
        chat = start()
        wait { !chat.busy }
        precondition(chat.approvals.isEmpty && texts(chat).first == "one" && texts(chat).last == "A" && chat.items.count == refused.count + 2)
        for (index, expected) in refused.enumerated() {
            let item = chat.items[index + 1], number = (100 + index) as NSNumber
            precondition(item.kind == .notice && item.text.contains(expected.notice), item.text)
            let reply = expected.reply.map { try! JSONSerialization.jsonObject(with: Data($0.utf8)) as! NSDictionary }
            precondition(result(number) == reply && (answer(number)?["error"] == nil) == (reply != nil))
        }
        end(chat)

        // A change that can no longer be shown takes its card away.
        codex(#"""
        open; turn t1; item started '{"type":"fileChange","id":"f","changes":[{"path":"/x/a","kind":{"type":"add"},"diff":""}]}'
        request 3 item/fileChange/requestApproval '"itemId":"f"'
        tell item/fileChange/patchUpdated '"itemId":"f","changes":[{"path":"/x/a","kind":{"type":"future"},"diff":""}]'
        answered 3; finish t1; ask never
        """#)
        chat = start()
        wait { !chat.busy }
        precondition(chat.approvals.isEmpty && result(3 as NSNumber) == ["decision": "decline"])
        end(chat)

        // Withdrawn: by Codex, with its turn (also a subagent's), and with the
        // process. A question inside an answer stays when only the turn ends.
        let gate = folder.appendingPathComponent("gate").path
        func go() { FileManager.default.createFile(atPath: gate, contents: nil) }
        let hold = "while [ ! -e '\(gate)' ]; do sleep 0.02; done; rm '\(gate)'"
        codex("""
        open; turn t1; command 1 one; command '"1"' two; command 2 three; command 3 four c2 s1; question q; \(hold)
        tell serverRequest/resolved '"requestId":"1"'; \(hold); finish t1; \(hold)
        tell turn/completed '"turn":{"id":"s1","status":"completed"}' c2; \(hold); exit 0
        """)
        chat = start()
        func open() -> [String] { chat.approvals.map { $0.isQuestion ? "?" : $0.blocks[0].text } }
        wait { open() == ["one", "two", "three", "four", "?"] }
        go(); wait { open() == ["one", "three", "four", "?"] }
        go(); wait { open() == ["four", "?"] }
        precondition(!chat.busy)
        go(); wait { open() == ["?"] }
        precondition(texts(chat) == ["one"])
        go(); wait { !running() && chat.approvals.isEmpty }
        let asked = "Tea or coffee?\n- Tea\n- Coffee"
        precondition(texts(chat) == ["one", asked] && received().allSatisfy { $0["method"] != nil })
        end(chat)

        // Stop, and the end of the process during the turn.
        codex("open; turn t1; command 1 one; question q; ask 'turn??interrupt'; command 2 two; answered 2; finish t1 interrupted; ask never")
        chat = start()
        wait { chat.approvals.count == 2 }
        chat.interrupt()
        precondition(chat.approvals.isEmpty)
        wait { !chat.busy && !running() }
        precondition(chat.approvals.isEmpty && texts(chat) == ["one", asked] && answer(1 as NSNumber) == nil)
        precondition(result(2 as NSNumber) == ["decision": "decline"])
        codex("open; turn t1; command 1 one; \(hold); exit 1")
        chat = start()
        wait { chat.approvals.count == 1 }
        go(); wait { !chat.busy && !running() }
        precondition(chat.approvals.isEmpty && chat.turn.stopped)

        // Questions inside answers, shown once: answered during the turn,
        // skipped after it, and closed by a normal message.
        codex("""
        open; turn t1; question q; ask 'turn??start'; reply '{"turn":{"id":"t1"}}'; took; question r; finish t1
        turn t2; question s; ask 'turn??start'; reply '{"turn":{"id":"t2"}}'; took; finish t2; ask never
        """)
        chat = start()
        wait { chat.approvals.count == 1 }
        precondition(texts(chat) == ["one"] && chat.approvals[0].isQuestion)
        let card = chat.approvals[0].input["questions"] as! [[String: Any]]
        precondition(card.count == 1 && card[0]["question"] as? String == "Tea or coffee?")
        precondition((card[0]["options"] as! [[String: String]]).map { $0["label"] } == ["Tea", "Coffee"])
        chat.allow(chat.approvals[0], always: false, answers: ["0": "Coffee"])
        wait { !chat.busy }
        precondition(texts(chat) == ["one", asked, "Coffee"] && chat.approvals.count == 1)
        chat.deny(chat.approvals[0])
        wait { chat.approvals.count == 1 }
        precondition(chat.busy && chat.send("water"))
        precondition(chat.approvals.isEmpty)
        wait { !chat.busy }
        precondition(texts(chat) == ["one", asked, "Coffee", asked, "No answer", asked, "water"])
        let messages = parameters("turn/start").map { ($0["input"] as! [[String: Any]])[0]["text"] as! String }
        precondition(messages == ["one", "Coffee", "No answer", "water"] && accepted == nil)
        end(chat)

        // An answer that did not arrive comes back to the message box. "No answer" does not.
        for ending in ["ask never", "reply '{\"turn\":{\"id\":\"t1\"}}'; finish t1 failed '{\"message\":\"offline\"}'; ask never", "exit 1"] {
            for skip in [false, true] {
                codex("open; turn t1; question q; ask 'turn??start'; \(ending)")
                chat = start()
                wait { chat.approvals.count == 1 }
                if skip { chat.deny(chat.approvals[0]) } else { chat.allow(chat.approvals[0], always: false, answers: ["0": "Coffee"]) }
                precondition(chat.undelivered == (skip ? [] : ["Coffee"]))
                precondition(texts(chat) == ["one", asked, skip ? "No answer" : "Coffee"])
                wait { parameters("turn/start").count == 2 }
                if ending == "ask never" { chat.interrupt() }
                wait { !chat.busy }
                precondition(returned == (skip ? [] : ["Coffee"]) && chat.undelivered.isEmpty)
                precondition(texts(chat).contains("No answer") == skip && !texts(chat).contains("Coffee"))
                end(chat)
            }
        }

        // The same card for questions sent as a request, answered by their ids.
        let two = #""itemId":"i","questions":[{"id":"q1","header":"","question":"Tea?","isOther":true,"isSecret":false,"options":[{"label":"Yes","description":"Hot"}]},{"id":"q2","header":"","question":"Why?","isOther":true,"isSecret":false,"options":null}]"#
        let input = "item/tool/requestUserInput"
        codex("open; turn t1; request 7 \(input) '\(two)'; request 8 \(input) '\(two)'; request 9 \(input) '\(two)'; answered 7; answered 8; ask 'turn??start'; reply '{\"turn\":{\"id\":\"t1\"}}'; took; finish t1; ask never")
        chat = start()
        wait { chat.approvals.count == 3 }
        let pair = chat.approvals[0].input["questions"] as! [[String: Any]]
        precondition(pair.map { $0["question"] as? String } == ["Tea?", "Why?"] && (pair[1]["options"] as! [Any]).isEmpty)
        chat.allow(chat.approvals[0], always: false, answers: ["q1": "Yes", "q2": "plum"])
        chat.deny(chat.approvals[0])
        precondition(chat.send("go on") && chat.approvals.isEmpty)
        wait { !chat.busy }
        let both = "Tea?\n- Yes\n\nWhy?"
        precondition(texts(chat) == ["one", both, "Tea?: Yes\nWhy?: plum", both, "No answer", both, "go on"])
        precondition(result(7 as NSNumber) == ["answers": ["q1": ["answers": ["Yes"]], "q2": ["answers": ["plum"]]]])
        for number in [8, 9] { precondition(result(number as NSNumber) == ["answers": [:] as [String: Any]]) }
        end(chat)

        // The cards of Claude, and text that must not hide anything.
        func claude(_ tool: String, _ input: [String: Any]) -> ApprovalRequest { ApprovalRequest(id: "c", toolName: tool, input: input, suggestions: []) }
        let bash = claude("Bash", ["command": "ls", "description": "List"])
        precondition(bash.title == "Allow Claude to run this command?" && bash.reason == "List" && boxes(bash) == ["ls"])
        precondition(claude("WebFetch", ["url": "u"]).title == "Allow Claude to use WebFetch?" && claude("Bash", ["command": "ls"]).reason.isEmpty)
        precondition("a\u{202E}b\u{1B}\tc\r\nd".showingHidden == "a\\u{202e}b\\u{1b}\tc\nd")
        let lines = (0..<250).map(String.init).joined(separator: "\n")
        precondition(lines.inParts.count == 3 && lines.inParts.joined(separator: "\n") == lines && "".inParts == [""])
    }

    /// Blocked tabs and the new chat, without a window. Nothing is sent.
    @MainActor
    private static func checkWorkspace() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let agent = AgentID.allCases.last!, reason = WorkspaceController.blockedText
        let started = SavedTab(id: UUID(), project: project.path, agent: agent, model: "m", effort: "high", conversation: "c1")
        let unstarted = SavedTab(id: UUID(), project: project.path, agent: agent)
        let store = SessionStore(folder: folder)
        store.open(project)
        let free = WorkspaceController(store: store)
        let blocked = WorkspaceController(store: store, blocked: [started.id, unstarted.id])

        let chat = blocked.session(for: started, in: project, text: "keep")
        chat.chat!.restored(Loaded())
        precondition(!chat.chat!.send("x") && !chat.chat!.started && chat.chatDraft == "keep")
        precondition(chat.chat!.items.last!.text == reason && !chat.usable)
        let composer = blocked.session(for: unstarted, in: project, text: "keep")
        precondition(composer.setup!.errorMessage == reason && !composer.usable)
        do {
            try composer.setup!.onLaunch!(LaunchRequest(agent: agent, project: project, model: nil, effort: nil, prompt: "x"))
            preconditionFailure("ran beside a leftover agent")
        } catch { precondition(error.localizedDescription == reason) }
        precondition(!composer.chat!.started && composer.setup!.prompt == "keep")

        let old = free.session(for: started, in: project, text: "unsent")
        precondition(old.usable && free.session(for: unstarted, in: project, text: "").usable)
        store.add(old)
        free.newChat(from: old)
        let new = store.selected!
        precondition(new !== old && store.sessions.count == 2 && new.project == project && new.agent == agent)
        precondition(new.saved.model == "m" && new.saved.effort == "high" && new.setup!.prompt == "unsent")
        precondition(old.chatDraft.isEmpty && !new.chat!.started && !new.busy && !old.chat!.started)
    }

    /// With real processes, in a temporary folder.
    private static func checkLeftovers() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        func files() -> [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.sorted() ?? [] }
        /// A shell with a child in its own process group, as the agents run commands.
        func start(tab: UUID) -> (process: Process, record: AgentRecord, child: AgentRecord) {
            let process = Process(), output = Pipe()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            process.arguments = ["-c", "set -m; sleep 60 >/dev/null & echo $!; wait"]
            process.standardOutput = output
            try! process.run()
            let child = pid_t(String(decoding: output.fileHandleForReading.availableData, as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines))!
            return (process, AgentRecords.record(of: process.processIdentifier, tab: tab)!, AgentRecords.record(of: child, tab: tab)!)
        }
        func runs(_ record: AgentRecord) -> Bool { !AgentRecords.isGone(record.pid, record.started) }

        precondition(AgentRecords.endLeftovers(in: folder).isEmpty)
        let tab = UUID()
        let agent = start(tab: tab)
        precondition(getpgid(agent.child.pid) != getpgid(agent.record.pid))

        // Its AgentPier, this process, still runs.
        AgentRecords.save(agent.record, in: folder)
        precondition(AgentRecords.endLeftovers(in: folder).isEmpty && runs(agent.record) && files().count == 1)

        // Another process has the number now.
        var orphan = agent.record
        orphan.ownerStarted -= 1
        var reused = orphan
        reused.started -= 1
        AgentRecords.save(reused, in: folder)
        precondition(AgentRecords.endLeftovers(in: folder).isEmpty && runs(agent.record) && files().isEmpty)

        // It does not end: the tab is reported and the records stay.
        AgentRecords.save(orphan, in: folder)
        var sent: [Int32] = []
        let stuck = AgentRecords.endLeftovers(in: folder, grace: 0.1, force: 0.1) { sent.append($1) }
        precondition(stuck == [tab] && sent == [SIGTERM, SIGTERM, SIGKILL, SIGKILL])
        precondition(files() == [agent.record.pid, agent.child.pid].map { "\($0).json" }.sorted())

        // It ends, with its child. The owner's number now belongs to another user.
        orphan.owner = 1
        AgentRecords.save(orphan, in: folder)
        precondition(AgentRecords.endLeftovers(in: folder).isEmpty)
        precondition(!runs(agent.record) && !runs(agent.child) && files().isEmpty)
    }

    /// A first message is unsent text until the agent answers.
    @MainActor
    private static func checkFirstMessage(in project: Project) {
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
