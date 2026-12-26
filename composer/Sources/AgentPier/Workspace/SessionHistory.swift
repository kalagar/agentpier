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
            let missing = isMissing(text)
            return Loaded(missing: missing, unreadable: !missing)
        }
    }

    /// Codex's error says that the conversation is gone.
    private static func isMissing(_ error: String) -> Bool {
        ["not loaded", "not found", "no rollout", "missing source rollout"].contains { error.contains($0) }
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

        precondition(ResumeFailure.reason(in: "a warning\nError: thread/resume: thread/resume failed: no rollout\n")
                     == "Error: thread/resume: thread/resume failed: no rollout")
        precondition(ResumeFailure.reason(in: "No conversation found with session ID: x") != nil)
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
            try! Data("#!/bin/sh\n\(script)\n".utf8).write(to: file)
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

        /// Starts a chat on a stub, sends what it takes and waits for the end.
        func run(_ name: String, _ script: String) -> (failure: ResumeFailure?, items: [ChatItem]) {
            stub(name, script)
            let chat: any AgentChat = name == "codex"
                ? CodexChat(agent: AgentID(rawValue: "codex"), directory: folder.path, arguments: [], prompt: "first",
                            tab: tab, resuming: "c1")
                : ClaudeChat(agent: AgentID(rawValue: "claude-personal"), directory: folder.path, arguments: [], prompt: "first",
                             tab: tab, resuming: "c1")
            var failure: ResumeFailure?
            chat.onResumeFailed = { failure = $0 }
            _ = chat.send("second") // Codex takes one message at a time.
            wait { !chat.busy && (name == "codex" || chat.ended) && recorded().isEmpty }
            return (failure, chat.items)
        }

        // The answers of Claude 2.1.358 and codex-cli 0.180.0.
        let claude = run("claude", #"echo '{"type":"result","is_error":true,"errors":["No conversation found with session ID: c1"]}'; exit 1"#)
        precondition(claude.failure?.reason == "No conversation found with session ID: c1")
        precondition(claude.failure?.unsent == "first\n\nsecond" && !claude.items.contains { $0.kind == .user })
        let gone = "echo 'Error: thread/resume: thread/resume failed: no rollout found' >&2; exit 1"
        let codex = run("codex", "exec 1>&-; sleep 0.3; echo 'an unrelated line' >&2; \(gone)")
        precondition(codex.failure?.reason == "Error: thread/resume: thread/resume failed: no rollout found")
        precondition(codex.failure?.unsent == "first" && codex.failure?.acceptedBefore == false && codex.items.isEmpty)

        // The conversation still exists after a connection error.
        let claudeOffline = run("claude", #"echo '{"type":"result","is_error":true,"result":"API Error: Connection error."}'; exit 1"#)
        precondition(claudeOffline.failure == nil && claudeOffline.items.first?.text == "first")
        let codexOffline = run("codex", "echo 'Error: stream disconnected: Connection error.' >&2; exit 1")
        precondition(codexOffline.failure == nil && codexOffline.items.map(\.kind) == [.user, .notice])

        // Codex starts a process per turn, so the second one can fail too.
        stub("codex", #"echo '{"type":"turn.started"}'; echo '{"type":"turn.completed"}'"#)
        let later = CodexChat(agent: AgentID(rawValue: "codex"), directory: folder.path, arguments: [], prompt: "one",
                              tab: tab, resuming: "c1")
        var failure: ResumeFailure?
        later.onResumeFailed = { failure = $0 }
        wait { !later.busy && recorded().isEmpty }
        stub("codex", gone)
        precondition(failure == nil && later.send("two"))
        wait { !later.busy && recorded().isEmpty }
        precondition(failure?.acceptedBefore == true && failure?.unsent == "two" && later.items.map(\.text) == ["one"])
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
