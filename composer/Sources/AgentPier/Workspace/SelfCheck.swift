import AppKit
import SwiftUI
import os

/// Short messages in the checks.
extension Draft: ExpressibleByStringLiteral {
    init(stringLiteral text: String) { self.init(text: text) }
}

extension SessionHistory {
    /// `AgentPier --self-check`: both parsers against made-up conversations, then
    /// the rows of the message box, tab states, project and tab selection, the saved state, stopped chats, failed
    /// resumes, both agents with stubs, permission modes, images and files, mentions, cards in a tab, provider looks, leftover agents, past
    /// conversations, the search, the usage, the arrow keys in a chat, the days log, the zoom,
    /// formatted answers, the cards of edits, commands and reads, the side panel and its layout, and its changes, browser and side chat tabs.
    static func selfCheck() {
        // Neither the user's choices nor their file take part.
        PreferencesStore.fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            "\(UUID().uuidString)/preferences.json")
        defer {
            try? FileManager.default.removeItem(
                at: PreferencesStore.fileURL.deletingLastPathComponent())
        }
        // Controls move to a new line before one is cut; the last stays at the right edge.
        let controls = [
            CGSize(width: 100, height: 34), CGSize(width: 80, height: 34),
            CGSize(width: 78, height: 36),
        ]
        func origins(_ width: CGFloat) -> [CGPoint] {
            WrappingRow(spacing: 10).frames(controls, width: width).map(\.origin)
        }
        precondition(
            origins(278) == [CGPoint(x: 0, y: 1), CGPoint(x: 110, y: 1), CGPoint(x: 200, y: 0)])
        precondition(
            origins(277) == [CGPoint(x: 0, y: 0), CGPoint(x: 110, y: 0), CGPoint(x: 199, y: 44)])
        precondition(
            origins(100) == [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 44), CGPoint(x: 22, y: 88)])

        func describe(_ items: [ChatItem]) -> [String] {
            items.map {
                "\($0.kind) \($0.kind == .tool ? "\($0.toolName) \($0.output ?? "nil") \($0.failed)" : $0.text)"
            }
        }
        let claude = parseClaude(
            Data(
                """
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
                {"type":"user","message":{"content":[{"type":"text","text":"<ide_opened_file>x</ide_opened_file>"},{"type":"text","text":"Then\\n\\n```\\n  a 👩🏻‍💻\\n```"}]}}
                {"type":"user","message":{"content":"<ci-monitor-event>x</ci-monitor-event>"}}
                {"type":"future-type","message":{"content":"?"}}
                {"type":"ai-title","aiTitle":"Bug fix"}
                """.utf8))
        precondition(
            describe(claude.items) == [
                "user Fix the bug", "tool Bash boom true", "assistant Done", "user /cost now",
                "user Then\n\n```\n  a 👩🏻‍💻\n```",
            ])
        precondition(claude.name == "Bug fix" && !claude.unreadable)
        precondition(parseClaude(Data("{\"type\":\"new\"}\n".utf8)).unreadable)

        let codex = parseCodex([
            "preview": "Add tests",
            "turns": [
                [
                    "items": [
                        [
                            "type": "userMessage",
                            "content": [["type": "text", "text": "Add tests"]],
                        ],
                        ["type": "reasoning"],
                        [
                            "type": "commandExecution", "command": "ls", "aggregatedOutput": "a",
                            "exitCode": 1, "status": "failed",
                        ],
                        [
                            "type": "fileChange", "status": "completed",
                            "changes": [["path": "a.swift", "kind": ["type": "add"]]],
                        ],
                        ["type": "commandExecution", "command": "sleep", "status": "inProgress"],
                        ["type": "agentMessage", "text": "Added"],
                    ]
                ]
            ],
        ])
        precondition(
            describe(codex.items) == [
                "user Add tests", "tool Bash a true", "tool Edit add a.swift false",
                "tool Bash nil false", "assistant Added",
            ])
        precondition(codex.name == "Add tests")
        precondition(
            isMissing("invalid paginated history lineage for c1: missing source rollout")
                && !isMissing("Connection error."))
        checkZoom()
        checkTabs()
        checkDaysLog()
        checkMarkdown()
        checkTools()
        MainActor.assumeIsolated {
            // First: it runs the main queue, where a composer would look for real models.
            checkAgentProcesses()
            checkPast()
            checkStore()
            checkSavedState()
            checkStopped()
            checkWorkspace()
            checkPastTabs()
            checkSearch()
            checkUsage()
            checkTabStrip()
            checkSidePanel()
            checkChanges()
            checkBrowser()
            checkWindowHeader()
            checkPanelLayout()
            checkProviders()
            checkRecall()
            checkAttachments()
            checkMentions()
            checkMarkdownViews()
            checkToolViews()
        }
        checkLeftovers()
        print("Self-check passed.")
    }

    private static func checkTabs() {
        var turn = TurnState()
        func state(asking: Bool = false, ended: Bool = false, front: Bool = false, seen: Int = 0)
            -> TabState
        {
            TabState(turn: turn, asking: asking, ended: ended, front: front, seen: seen)
        }
        precondition(state() == .idle)
        turn.busy = true
        precondition(
            state() == .working && state(asking: true) == .needsYou
                && state(asking: true, ended: true) == .stopped)
        turn.busy = true  // A second message during the turn does not end it.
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

    /// A new chat that nothing may start.
    @MainActor
    static func unstarted(in project: Project) -> Session {
        Session(
            id: UUID(), agent: .fallback, project: project, preference: LaunchPreference(),
            chat: DeferredChat(project: project) { _ in preconditionFailure("started") })
    }

    /// The folders do not exist, so no agent starts.
    @MainActor
    private static func checkStore() {
        let store = SessionStore()
        let a = Project(path: "/nonexistent/a", lastOpened: nil, isFavorite: false)
        let b = Project(path: "/nonexistent/b", lastOpened: nil, isFavorite: false)
        [a, b, a].forEach { store.open($0) }
        precondition(store.projects == [a, b] && store.selectedProject == a && store.isMissing(a))

        let tabs = (0..<3).map { _ in unstarted(in: a) }
        tabs.forEach(store.add)
        precondition(store.selected === tabs[2])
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

        let chat = DeferredChat(project: a) { _ in
            preconditionFailure("started in a missing folder")
        }
        precondition(!chat.send("one") && !chat.send("two") && !chat.started)
        precondition(chat.items.map(\.text) == [a.missingText])
    }

    /// In a temporary folder, with projects that do not exist, so nothing starts.
    @MainActor
    private static func checkSavedState() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        func write(_ text: String, _ name: String) {
            try! Data(text.utf8).write(to: folder.appendingPathComponent(name))
        }
        func read(_ name: String) -> String? {
            try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
        }
        func files() -> [String] {
            try! FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
        }
        let a = Project(path: "/nonexistent/a", lastOpened: nil, isFavorite: false)
        let b = Project(path: "/nonexistent/b", lastOpened: nil, isFavorite: false)

        // Everything comes back as it was written.
        let store = SessionStore(folder: folder)
        precondition(store.load().saved.tabs(with: []).isEmpty)
        [b, a].forEach { store.open($0) }
        let agent = AgentID(rawValue: "removed-account")
        func chat(_ id: String) -> DeferredChat {
            DeferredChat(restoring: id, agent: agent, project: a, unavailable: "no account") { _ in
                preconditionFailure("ran without its account")
            }
        }
        let started = Session(
            id: UUID(), agent: agent, project: a,
            preference: LaunchPreference(model: "m", effort: "high"), chat: chat("c1"))
        let other = Self.unstarted(in: a)
        let terminals = (0..<2).map { _ in SideTab(in: a) }
        [started, other].forEach(store.add)
        terminals.forEach(started.add)
        started.select(terminals[0])
        store.select(started)
        started.chatDraft = "half-written"
        store.save()
        let (saved, drafts, aside) = SessionStore(folder: folder).load()
        precondition(
            aside.isEmpty
                && saved.projects == [.init(path: b.path), .init(path: a.path, front: started.id)])
        precondition(
            saved.tabs(with: drafts) == [started.saved, other.saved]
                && saved.selectedProject == a.path)
        precondition(drafts == [SavedDraft(tab: started.saved, text: "half-written")])
        precondition(!read("sessions.json")!.contains("half-written"))
        precondition(
            started.saved.side == terminals.map(\.saved)
                && started.saved.sideFront == terminals[0].id && other.saved.side == nil)

        // The fields that versions from before this file format read.
        let old =
            try! JSONSerialization.jsonObject(with: Data(read("sessions.json")!.utf8))
            as! [String: Any]
        let entry = (old["sessions"] as! [[String: String]])
        precondition(
            entry == [
                [
                    "id": "c1", "agent": agent.rawValue, "project": a.path, "model": "m",
                    "effort": "high",
                ]
            ])
        precondition(old["version"] as? Int == 1 && old["selected"] as? String == "c1")

        // A chat without its account keeps its text and does not run.
        started.chat.restored(Loaded(items: [ChatItem(kind: .user, text: "hi")]))
        precondition(!started.chat.send("x") && !started.chat.ended && !started.usable)
        precondition(started.chat.items.map(\.text) == ["hi", "no account"])
        precondition(
            AgentID(rawValue: "removed-account").label == "removed-account" && !agent.isKnown)

        let gone = chat("c9")
        gone.restored(Loaded(missing: true))
        precondition(!gone.ended && gone.items.last?.text == "no account")

        // A file from an older version, which knows started chats only. The
        // draft finds its chat again, and an unstarted tab returns with its text.
        write(
            #"{"version":1,"selected":"c1","sessions":[{"id":"c0","agent":"codex","project":"/x"},{"id":"c1","agent":"codex","project":"/x"}]}"#,
            "sessions.json")
        let unstarted = SavedTab(id: UUID(), project: b.path, agent: agent)
        let older = SessionStore(folder: folder).load().saved
        let tabs = older.tabs(with: drafts + [SavedDraft(tab: unstarted, text: "new")])
        precondition(older.selected == "c1" && tabs.map(\.conversation) == ["c0", "c1", nil])
        precondition(tabs[1].id == started.id && tabs[2] == unstarted)

        // Closing keeps the text for reopening; removing the project does not.
        store.close(started)
        store.close(other)
        precondition(store.draftCount(in: a) == 1 && store.draftCount(in: b) == 0)
        precondition(store.takeLastClosed()?.tab == other.saved)
        precondition(store.takeLastClosed() == drafts[0] && !store.canReopen)
        store.add(Self.unstarted(in: a))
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
        precondition(
            result.saved == SavedSessions() && result.aside.count == 2
                && damaged.blockedFiles.isEmpty)
        precondition(read(result.aside[0]) == "not json" && read("sessions.json") == nil)
        damaged.save()
        precondition(read(result.aside[0]) == "not json" && read("sessions.json") != nil)

        // It is not overwritten when it cannot be renamed.
        write("still not json", "sessions.json")
        try! FileManager.default.setAttributes(
            [.posixPermissions: 0o500], ofItemAtPath: folder.path)
        let stuck = SessionStore(folder: folder)
        precondition(stuck.load().aside.isEmpty && stuck.blockedFiles.count == 2)
        try! FileManager.default.setAttributes(
            [.posixPermissions: 0o700], ofItemAtPath: folder.path)
        stuck.open(a)
        stuck.add(
            Session(
                id: UUID(), agent: agent, project: a, preference: LaunchPreference(),
                chat: chat("c1")))
        stuck.selected!.chatDraft = "not saved"
        stuck.save()
        precondition(stuck.unsavedDrafts == 1 && store.unsavedDrafts == 0)
        precondition(read("sessions.json") == "still not json" && files().count == 4)

        checkFirstMessage(in: a)
    }

    final class Fake: AgentChat {
        var items: [ChatItem] = [], approvals: [ApprovalRequest] = [], turn = TurnState()
        var ended = false, sessionID: String?, answered = false
        var onResumeFailed: ((ResumeFailure) -> Void)?
        var onReturned: ((_ drafts: [Draft], _ accepted: Bool) -> Void)?
        var undelivered: [Draft] = []
        func send(_ draft: Draft) -> Bool { true }
        func interrupt() {}
        func stop() {}
        var allowed = 0
        func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {
            allowed += 1
        }
        func deny(_ request: ApprovalRequest) {}
    }

    /// The mark of a chat that the app closed on, and a conversation that is gone.
    @MainActor
    private static func checkStopped() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let agent = AgentID(rawValue: "codex")
        let past = Date(timeIntervalSince1970: 1_000_000)
        let store = SessionStore(folder: folder)
        store.open(project)
        func tab(_ fake: Fake, stopped: Date?) -> Session {
            let chat = DeferredChat(
                restoring: "c1", agent: agent, project: project, stopped: stopped
            ) { _ in fake }
            let session = Session(
                id: UUID(), agent: agent, project: project, preference: LaunchPreference(),
                chat: chat)
            store.add(session)
            return session
        }
        func savedStop(_ session: Session) -> Date? {
            store.save()
            return SessionStore(folder: folder).load().saved.tabs!.first { $0.id == session.id }!
                .stopped
        }

        // Kept over restarts, and cleared by the next message.
        let fake = Fake()
        let session = tab(fake, stopped: past)
        let chat = session.chat
        chat.restored(Loaded(items: [ChatItem(kind: .user, text: "hi")]))
        precondition(
            chat.items.map(\.kind) == [.user, .stopped, .info]
                && chat.items[1].text.contains("while Codex was working"))
        precondition(
            store.state(of: session) == .stopped && store.urgentState(of: project) == .stopped
                && savedStop(session) == past)
        precondition(!chat.send(" ") && chat.stopped == past)
        precondition(
            chat.send("go") && chat.stopped == nil && savedStop(session) == nil
                && store.urgentState(of: project) == nil)
        precondition(chat.items.map(\.kind) == [.user, .stopped])

        // Now while it works; closing the tab is not a stop by the app.
        fake.turn.busy = true
        precondition(savedStop(session)! > past)
        store.close(session)
        precondition(store.takeLastClosed()!.tab.stopped == nil)

        // The conversation is gone when a message is sent.
        let failing = Fake()
        let lost = tab(failing, stopped: past)
        lost.chat.restored(Loaded())
        precondition(lost.chat.send("first"))
        lost.chatDraft = "newer"
        failing.ended = true
        failing.onResumeFailed!(ResumeFailure(reason: "gone", unsent: "first"))
        precondition(
            lost.chatDraft == "first\n\nnewer" && lost.chat.ended && savedStop(lost) == past)
        precondition(lost.chat.items.last!.kind == .gone && lost.chat.items.last!.text == "gone")
        precondition(!lost.chat.items.contains { $0.kind == .info })

        // Two messages before the failure keep the mark. Once the conversation
        // took a message, a later failure does not bring it back.
        for accepted in [false, true] {
            let fake = Fake()
            let chat = tab(fake, stopped: past).chat
            chat.restored(Loaded())
            precondition(chat.send("one") && chat.send("two") && chat.stopped == nil)
            fake.onResumeFailed!(
                ResumeFailure(reason: "gone", unsent: "", acceptedBefore: accepted))
            precondition(chat.stopped == (accepted ? nil : past))
        }

        // The date shows only when it was not today.
        for (date, shown) in [(past, true), (Date(), false)] {
            let chat = tab(Fake(), stopped: date).chat
            chat.restored(Loaded())
            let day = date.formatted(date: .abbreviated, time: .omitted)
            precondition(chat.items.first { $0.kind == .stopped }!.text.contains(day) == shown)
        }

        // Gone at the start. A missing folder is named instead, without the offer.
        let missing = tab(Fake(), stopped: nil).chat
        missing.restored(Loaded(missing: true))
        precondition(missing.ended && missing.items.map(\.kind) == [.gone])
        let nowhere = Project(path: "/nonexistent/a", lastOpened: nil, isFavorite: false)
        let homeless = DeferredChat(restoring: "c2", agent: agent, project: nowhere, stopped: past)
        { _ in preconditionFailure("started in a missing folder") }
        homeless.restored(Loaded(missing: true))
        precondition(
            !homeless.ended && homeless.items.last!.text == nowhere.missingText
                && !homeless.items.contains { [.gone, .info].contains($0.kind) })

        // An agent that could not be ended: no message, no offer, the text stays.
        let blocked = DeferredChat(
            restoring: "c3", agent: agent, project: project, stopped: past,
            unavailable: "still runs"
        ) { _ in
            preconditionFailure("ran beside a leftover agent")
        }
        blocked.restored(Loaded(missing: true))
        precondition(!blocked.send("x") && blocked.items.last!.text == "still runs")
        precondition(!blocked.items.contains { [.gone, .info].contains($0.kind) })

        // Messages come back while the tab goes on. The mark stays until the
        // conversation takes one.
        for accepted in [false, true] {
            let fake = Fake()
            let session = tab(fake, stopped: past)
            let chat = session.chat
            chat.restored(Loaded())
            precondition(chat.send("one") && chat.stopped == nil)
            session.chatDraft = "newer"
            fake.undelivered = ["one"]
            precondition(session.unsent == "one\n\nnewer")  // What a crash would leave.
            fake.undelivered = []
            fake.onReturned!(["one"], accepted)
            precondition(session.chatDraft == "one\n\nnewer" && session.unsent == session.chatDraft)
            precondition(
                !chat.ended && chat.stopped == (accepted ? nil : past)
                    && !chat.items.contains { $0.kind == .gone })
        }

        precondition(
            ResumeFailure.reason(in: "a warning\nNo conversation found with session ID: x\n")
                == "No conversation found with session ID: x")
        precondition(ResumeFailure.reason(in: "API Error: Connection error.") == nil)
    }

    /// Records and failed resumes with real processes, but stubs for the agents.
    @MainActor
    private static func checkAgentProcesses() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let records = AgentRecords.folder
        let path = String(cString: getenv("PATH"))
        let dotfiles = getenv("ZDOTDIR").map { String(cString: $0) }
        AgentRecords.folder = folder.appendingPathComponent("agents")
        setenv("PATH", "\(folder.path):\(path)", 1)
        setenv("ZDOTDIR", folder.path, 1)  // The login shell reads no profile of the user.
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
            ((try? FileManager.default.contentsOfDirectory(atPath: AgentRecords.folder.path)) ?? [])
                .map {
                    let record: AgentRecord? = try! StateFile($0, in: AgentRecords.folder).load()
                    return record!.tab
                }
        }
        /// Never the real agent.
        func stub(_ name: String, _ script: String) {
            let file = folder.appendingPathComponent(name)
            // Atomic, because a shell may still read the old one.
            try! Data("#!/bin/sh\n\(script)\n".utf8).write(to: file, options: .atomic)
            try! FileManager.default.setAttributes(
                [.posixPermissions: 0o755], ofItemAtPath: file.path)
            precondition(ExecutableLocator.find(name) == file.path)
        }

        // A record from the start of the process to its end.
        let process = Process()
        let tab = UUID()
        process.executableURL = URL(fileURLWithPath: "/bin/sleep")
        process.arguments = ["0.3"]
        try! AgentRecords.run(process, tab: tab)
        precondition(recorded() == [tab])
        wait { recorded().isEmpty }

        /// Starts a chat on a stub, sends two messages and waits for the end.
        func claude(_ script: String) -> (failure: ResumeFailure?, items: [ChatItem]) {
            stub("claude", script)
            let chat = ClaudeChat(
                agent: AgentID(rawValue: "claude-personal"), directory: folder.path, arguments: [],
                prompt: "first", tab: tab, resuming: "c1")
            var failure: ResumeFailure?
            chat.onResumeFailed = { failure = $0 }
            _ = chat.send("second")
            wait { !chat.busy && chat.ended && recorded().isEmpty }
            return (failure, chat.items)
        }

        // The answer of Claude 2.1.358.
        let gone = claude(
            #"echo '{"type":"result","is_error":true,"errors":["No conversation found with session ID: c1"]}'; exit 1"#
        )
        precondition(gone.failure?.reason == "No conversation found with session ID: c1")
        precondition(
            gone.failure?.unsent == "first\n\nsecond" && !gone.items.contains { $0.kind == .user })

        // The conversation still exists after a connection error.
        let offline = claude(
            #"echo '{"type":"result","is_error":true,"result":"API Error: Connection error."}'; exit 1"#
        )
        precondition(offline.failure == nil && offline.items.first?.text == "first")

        checkToolTurns(in: folder, stub: stub, wait: wait)
        wait { recorded().isEmpty }
        checkSuggestions(in: folder, stub: { stub("claude", $0) }, wait: wait)
        checkClaudeImages(in: folder, stub: { stub("claude", $0) }, wait: wait)
        checkPermissions(in: folder, stub: { stub("claude", $0) }, wait: wait)
        checkSignOut(in: folder, stub: { stub("claude", $0) }, wait: wait)
        checkSideChats(in: folder, stub: stub, wait: wait, running: { !recorded().isEmpty })
        checkCodex(
            in: folder, stub: { stub("codex", $0) }, wait: wait, running: { !recorded().isEmpty })
    }

    /// Claude's suggested next message, from the process to the chat field.
    @MainActor
    private static func checkSuggestions(
        in folder: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void
    ) {
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let agent = AgentID(rawValue: "claude-personal")
        let days = DaysLog.fileURL
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        defer { DaysLog.fileURL = days }
        /// Each `step` waits for the test to go on, then prints the messages.
        func start(_ steps: [[String]], last: String = "") -> (session: Session, go: () -> Void) {
            let gate = folder.appendingPathComponent(UUID().uuidString).path
            stub(
                #"case "$*" in *"--prompt-suggestions true"*) ;; *) exit 1;; esac"# + "\n"
                    + steps.enumerated().map { index, lines in
                        "while [ ! -e '\(gate).\(index)' ]; do sleep 0.02; done\n"
                            + lines.map { "echo '\($0)'" }.joined(separator: "\n")
                    }.joined(separator: "\n") + "\n" + last)
            let chat = DeferredChat(project: project) {
                ClaudeChat(
                    agent: agent, directory: folder.path, arguments: [], prompt: $0, tab: UUID())
            }
            let session = Session(
                id: UUID(), agent: agent, project: project, preference: LaunchPreference(),
                chat: chat)
            precondition(chat.send("one"))
            var step = 0
            return (
                session,
                {
                    FileManager.default.createFile(atPath: "\(gate).\(step)", contents: nil)
                    step += 1
                }
            )
        }
        let begin = #"{"type":"system","subtype":"init","session_id":"s"}"#
        let end = #"{"type":"result"}"#
        func idea(_ text: String) -> String {
            #"{"type":"prompt_suggestion","suggestion":"\#(text)"}"#
        }
        /// Shows that the messages before it were handled.
        func mark(_ text: String) -> String {
            #"{"type":"assistant","message":{"content":[{"type":"text","text":"\#(text)"}]}}"#
        }
        func waitFor(_ text: String, in session: Session) {
            wait { session.chat.items.contains { $0.text == text } }
        }

        // Shown, then gone for good when text is entered. Gone at the end.
        var (tab, go) = start([[begin, end, idea("a")], [idea("b")], []])
        go()
        wait { tab.suggestion == "a" }
        precondition(tab.chatDraft.isEmpty && !tab.hasDraft && tab.unsent == "one")
        precondition(!tab.chat.send(Draft(text: tab.chatDraft)) && tab.suggestion == "a")
        tab.chatDraft = "x"
        tab.chatDraft = ""
        precondition(tab.suggestion == nil)
        go()
        wait { tab.suggestion == "b" }
        go()
        wait { tab.chat.ended }
        precondition(tab.suggestion == nil && tab.chatDraft.isEmpty)

        // Gone with the output, although a child process keeps the errors open.
        (tab, go) = start([[begin, end, idea("a")], []], last: "sleep 1 >/dev/null &")
        go()
        wait { tab.suggestion == "a" }
        go()
        wait { tab.suggestion == nil }
        precondition(!tab.chat.ended)
        wait { tab.chat.ended }

        // Dropped while the field holds text.
        (tab, go) = start([[begin, end], [idea("a"), mark("seen")]])
        go()
        wait { !tab.busy }
        tab.chatDraft = "x"
        go()
        waitFor("seen", in: tab)
        precondition(tab.chatDraft == "x" && tab.suggestion == nil)
        tab.chatDraft = ""
        precondition(tab.suggestion == nil)
        wait { tab.chat.ended }

        // Dropped after the next message was sent, also when that turn ends.
        (tab, go) = start([
            [begin, end], [idea("late"), begin, mark("seen"), end, mark("done")], [],
        ])
        go()
        wait { !tab.busy }
        precondition(tab.chat.send("two"))
        go()
        waitFor("done", in: tab)
        precondition(!tab.busy && tab.suggestion == nil)
        go()
        wait { tab.chat.ended }

        // Two turns in a row: only the last one's suggestion shows.
        (tab, go) = start([
            [begin, end, idea("first"), mark("between")], [begin, end, idea("second")], [],
        ])
        precondition(tab.chat.send("two"))
        go()
        waitFor("between", in: tab)
        precondition(!tab.busy && tab.suggestion == nil)
        go()
        wait { tab.suggestion == "second" }
        go()
        wait { tab.chat.ended }
    }

    /// `CodexChat` with stubs that speak the interface of codex-cli 0.180.0.
    @MainActor
    private static func checkCodex(
        in folder: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void,
        running: @escaping () -> Bool
    ) {
        let log = folder.appendingPathComponent("log")
        /// What Codex received since the last stub.
        func received() -> [[String: Any]] {
            ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n")
                .compactMap {
                    try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any]
                }
        }
        func parameters(_ method: String) -> [[String: Any]] {
            received().filter { $0["method"] as? String == method }.map {
                $0["params"] as! [String: Any]
            }
        }
        /// `ask` waits for a request, or ends with the input. `message` is the
        /// client's id of the last message.
        func codex(_ script: String) {
            try? FileManager.default.removeItem(at: log)
            stub(
                #"""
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
        var returned: [String] = []
        var accepted: Bool?
        var failure: ResumeFailure?
        func start(
            _ prompt: Draft = "one", resuming id: String? = "c1",
            _ permission: PermissionMode = .askForApproval
        ) -> CodexChat {
            (returned, accepted, failure) = ([], nil, nil)
            let chat = CodexChat(
                agent: AgentID(rawValue: "codex"), directory: folder.path, model: "m",
                effort: "high", permission: permission,
                prompt: prompt, tab: UUID(), resuming: id)
            chat.onReturned = {
                returned += $0.map(\.text)
                accepted = $1
            }
            chat.onResumeFailed = { failure = $0 }
            return chat
        }
        func end(_ chat: CodexChat) {
            chat.stop()
            wait { !running() }
        }
        func texts(_ chat: CodexChat) -> [String] { chat.items.map(\.text) }

        // A new conversation: every kind of item, in order, and nothing twice.
        codex(
            #"""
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
        let shown = chat.items.map {
            $0.kind == .tool ? "\($0.toolName) \($0.output ?? "nil") \($0.failed)" : $0.text
        }
        precondition(
            shown == [
                "one", "First text", "Bash boom true", "Edit add a.swift false",
                "Edit update b.swift true",
                "s:t  true", "Search  false", "Second text",
            ])
        precondition(chat.items[6].input["query"] as? String == "plum")
        precondition(
            chat.answered && chat.sessionID == "c1" && chat.turn.finished == 1 && !chat.turn.stopped
        )
        precondition(chat.undelivered.isEmpty && accepted == nil && running())
        // The folder would change `config.toml`; see `startThread`.
        let opened = parameters("thread/start")[0]
        let limits = [
            "approvalPolicy": "on-request", "approvalsReviewer": "user",
            "sandbox": "workspace-write",
        ]
        precondition(opened as? [String: String] == limits)
        let sent = parameters("turn/start")[0]
        precondition(
            sent["model"] as? String == "m" && sent["effort"] as? String == "high"
                && sent["threadId"] as? String == "c1")
        end(chat)

        // Messages from before the conversation is open wait, in order. The
        // second joins the turn.
        codex(
            #"""
            open; turn t1; text a A; ask 'turn??start'; reply '{"turn":{"id":"t1"}}'; took; text b B
            finish t1; ask never
            """#)
        chat = start()
        precondition(
            chat.send("two") && texts(chat) == ["one", "two"] && chat.undelivered == ["one", "two"])
        wait { !chat.busy }
        precondition(
            texts(chat) == ["one", "two", "A", "B"] && chat.turn.finished == 1
                && chat.undelivered.isEmpty)
        let resumed = parameters("thread/resume")[0]
        precondition(
            resumed["threadId"] as? String == "c1" && resumed["cwd"] as? String == folder.path
                && limits.allSatisfy { resumed[$0.key] as? String == $0.value })
        end(chat)

        // An image alone, then with text and a file. Kept until Codex answers.
        let image = Attachment(path: testImage(in: folder, "one.png"))
        let file = Attachment(path: testFile(in: folder, "a b.txt"))
        codex(
            """
            open; turn t1; text a A; finish t1; turn t2; ask 'turn??interrupt'
            """)
        chat = start(Draft(text: "", attachments: [image]))
        precondition(chat.undelivered.map(\.attachments) == [[image]])
        wait { !chat.busy }
        precondition(
            chat.undelivered.isEmpty && chat.items[0].attachments == ["one.png"]
                && chat.items[0].text.isEmpty)
        precondition(
            parameters("turn/start")[0]["input"] as! [NSDictionary] == [
                ["type": "localImage", "path": image.path]
            ])
        precondition(chat.send(Draft(text: " go ", attachments: [file, image])))
        wait { parameters("turn/start").count == 2 }
        precondition(
            parameters("turn/start")[1]["input"] as! [NSDictionary]
                == [
                    ["type": "text", "text": "go\n\nAttached files:\n- \(file.path)"],
                    ["type": "localImage", "path": image.path],
                ])
        end(chat)
        // Refused at once, and by the turn. The image comes back with its text.
        for refusal in [
            "ask 'turn??start'; refuse 'bad image'",
            #"turn t1; finish t1 failed '{"message":"bad image"}'"#,
        ] {
            codex("open; \(refusal); ask never")
            chat = start(Draft(text: "look", attachments: [image]))
            var back: [Draft] = []
            chat.onReturned = { drafts, _ in back = drafts }
            wait { !chat.busy }
            precondition(
                back == [Draft(text: "look", attachments: [image])] && texts(chat) == ["bad image"]
                    && chat.undelivered.isEmpty)
            end(chat)
        }
        // Gone between Return and the start of Codex, which would not mind.
        let late = Attachment(path: testImage(in: folder, "late.png"))
        codex("open; ask never")
        chat = start(Draft(text: "look", attachments: [late]))
        try! FileManager.default.removeItem(atPath: late.path)
        wait { !chat.busy }
        precondition(
            returned == ["look"] && texts(chat) == ["“late.png” can't be found."]
                && parameters("turn/start").isEmpty)
        end(chat)

        // The turn ends just before the second message arrives. The third one's
        // reply comes after its turn.
        codex(
            #"""
            open; turn t1; text a A; ask 'turn??start'; finish t1; reply '{"turn":{"id":"t2"}}'; begin t2; took; text b B; finish t2
            ask 'turn??start'; begin t3; took; text c C; finish t3; reply '{"turn":{"id":"t3"}}'; ask never
            """#)
        chat = start()
        wait { chat.items.count == 2 }
        precondition(chat.busy && chat.send("two"))
        wait { !chat.busy }
        precondition(
            texts(chat) == ["one", "A", "two", "B"] && chat.turn.finished == 1 && accepted == nil)
        precondition(chat.send("three"))
        wait { !chat.busy }
        precondition(
            texts(chat).suffix(2) == ["three", "C"] && chat.turn.finished == 2 && accepted == nil)
        end(chat)

        // Refused, while the turn goes on.
        codex(
            "open; turn t1; text a A; ask 'turn??start'; refuse 'too much'; text a B; ask 'turn??start'; took; reply '{\"turn\":{\"id\":\"t1\"}}'; finish t1; ask never"
        )
        chat = start()
        wait { chat.items.count == 2 }
        precondition(chat.send("two"))
        wait { texts(chat) == ["one", "AB", "too much"] }
        precondition(
            chat.busy && returned == ["two"] && accepted == true && chat.items[2].kind == .notice)
        precondition(chat.send("three"))
        wait { !chat.busy }
        precondition(chat.turn.finished == 1 && returned == ["two"])
        end(chat)

        // Stop during a command. The old answer does not go on, and the next
        // message, sent at once, continues the conversation in a new process.
        codex(
            #"""
            open; turn t1; text a A; item started '{"type":"commandExecution","id":"b","command":"sleep","status":"inProgress"}'
            ask 'turn??interrupt'; reply '{}'; finish t1 interrupted; text a late; ask never
            """#)
        chat = start()
        wait { chat.items.count == 3 }
        chat.interrupt()
        precondition(chat.busy)
        wait { !chat.busy }
        precondition(
            chat.turn.stopped && chat.turn.finished == 0 && texts(chat) == ["one", "A", ""])
        precondition(
            chat.items[2].output == nil && chat.items[2].state == .stopped && accepted == nil
                && !chat.ended)
        precondition(parameters("turn/interrupt")[0]["turnId"] as? String == "t1")
        codex("open; turn t2; text c C; finish t2; ask never")
        precondition(chat.send("two") && chat.busy && !chat.turn.stopped)
        wait { !chat.busy }
        precondition(texts(chat) == ["one", "A", "", "two", "C"] && chat.turn.finished == 1)
        precondition(parameters("thread/resume")[0]["threadId"] as? String == "c1")
        end(chat)

        // Stop at the moment the answer ends, then a message.
        codex(
            "open; turn t1; text a A; ask 'turn??interrupt'; finish t1; refuse 'no active turn to interrupt'; ask never"
        )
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
        codex(
            "open; turn t1; text a A; ask 'turn??start'; reply '{\"turn\":{\"id\":\"t1\"}}'; ask never"
        )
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
        codex(
            #"""
            ask initialize; reply '{}'; ask 'thread??resume'; refuse 'no rollout found for thread id c1'
            ask 'thread??start'; opened; turn t2; text a A; finish t2; ask never
            """#)
        precondition(chat.send("two"))
        wait { !chat.busy }
        precondition(texts(chat) == ["two", "A"] && failure == nil && !chat.ended)
        end(chat)

        // Stop before Codex announces the turn, and Codex does not react.
        let announce = folder.appendingPathComponent("announce").path
        codex(
            "open; ask 'turn??start'; while [ ! -e '\(announce)' ]; do sleep 0.02; done; reply '{\"turn\":{\"id\":\"t1\"}}'; begin t1; took; ask never"
        )
        chat = start()
        wait { !parameters("turn/start").isEmpty }
        chat.interrupt()
        FileManager.default.createFile(atPath: announce, contents: nil)
        wait { !chat.busy }
        precondition(
            chat.undelivered.isEmpty && accepted == nil && chat.turn.stopped
                && chat.turn.finished == 0)
        end(chat)

        // The same from a conversation that was saved: it is gone.
        codex(
            "ask initialize; reply '{}'; ask 'thread??resume'; refuse 'no rollout found for thread id c1'; ask never"
        )
        chat = start()
        precondition(chat.send("two"))
        wait { !chat.busy && !running() }
        precondition(
            failure?.reason == "no rollout found for thread id c1"
                && failure?.unsent == "one\n\ntwo")
        precondition(
            failure?.acceptedBefore == false && chat.ended && chat.items.isEmpty && accepted == nil)

        // Other errors do not end the tab, also when something else is missing.
        let other = "Model provider `x` not found"
        let refusing =
            "ask initialize; reply '{}'; ask 'thread??resume'; refuse '\(other)'; ask never"
        codex(refusing)
        chat = start()
        wait { !chat.busy && !running() }
        precondition(
            failure == nil && !chat.ended && returned == ["one"] && accepted == false
                && texts(chat) == [other])

        // Nor do they start a new conversation in place of one that was not saved yet.
        codex(
            "open start; turn t1; ask 'turn??interrupt'; reply '{}'; finish t1 interrupted; ask never"
        )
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
            codex(
                """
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
            codex(
                "echo 'old noise' >&2; open; turn t1; sleep 0.1; text a A; ask 'turn??start'; printf '\\033[2m2026-01-02T03:04:05Z\\033[0m ERROR a log line\\n' >&2; \(reason.isEmpty ? "" : "echo '\(reason)' >&2;") exit 1"
            )
            chat = start()
            wait { chat.items.count == 2 }
            precondition(chat.send("two"))
            wait { !chat.busy && !running() }
            precondition(
                texts(chat) == [
                    "one", "A", reason.isEmpty ? "Codex stopped before finishing." : reason,
                ])
            precondition(
                chat.turn.stopped && !chat.ended && returned == ["two"] && accepted == true)
            codex("open; turn t2; text c C; finish t2; ask never")
            precondition(chat.send("three"))
            wait { !chat.busy }
            precondition(texts(chat).suffix(2) == ["three", "C"])
            precondition(
                limits.allSatisfy { parameters("thread/resume")[0][$0.key] as? String == $0.value })
            end(chat)
        }

        // It cannot start, or does not answer.
        codex("exec 1>&-; sleep 0.2; echo 'command not found: codex' >&2; exit 127")
        chat = start()
        wait { !chat.busy && !running() }
        precondition(
            texts(chat) == ["command not found: codex"] && returned == ["one"] && accepted == false
                && !chat.ended)
        let timeout = CodexChat.replyTimeout
        CodexChat.replyTimeout = .milliseconds(300)
        codex("ask never")
        chat = start()
        wait { !chat.busy && !running() }
        CodexChat.replyTimeout = timeout
        precondition(
            texts(chat) == ["Codex did not answer."] && returned == ["one"] && !chat.ended
                && failure == nil)

        // No answer to a second message: the running turn goes on past the
        // limit, and the message comes back after it.
        codex("open; turn t1; text a A; ask 'turn??start'; sleep 1; text a B; finish t1; ask never")
        chat = start()
        wait { chat.items.count == 2 }
        CodexChat.replyTimeout = .milliseconds(300)
        precondition(chat.send("two"))
        wait { !chat.busy && !running() }
        CodexChat.replyTimeout = timeout
        precondition(
            texts(chat) == ["one", "AB", "Codex did not answer."] && returned == ["two"]
                && !chat.ended)
        let nowhere = CodexChat(
            agent: AgentID(rawValue: "codex"), directory: "/nonexistent/a", model: nil, effort: nil,
            prompt: "one", tab: UUID())
        nowhere.onReturned = {
            returned = $0.map(\.text)
            accepted = $1
        }
        returned = []
        wait { !nowhere.busy }
        precondition(
            returned == ["one"] && nowhere.items.count == 1
                && nowhere.items[0].text.hasPrefix("Could not start Codex"))

        // One notice for all retries of a turn; the next turn works.
        codex(
            #"""
            open; turn t1; for n in 1 2 3; do tell error "\"turnId\":\"t1\",\"willRetry\":true,\"error\":{\"message\":\"Reconnecting... $n/3\"}"; done
            tell error '"turnId":"t1","willRetry":false,"error":{"message":"offline"}'; finish t1 failed '{"message":"offline"}'
            turn t2; finish t2 failed '{"message":"signed out"}'; turn t3; finish t3; ask never
            """#)
        chat = start()
        for message in ["two", "three"] {
            wait { !chat.busy }
            precondition(chat.send(Draft(text: message)))
        }
        wait { !chat.busy }
        precondition(
            texts(chat) == ["one", "offline", "two", "signed out", "three"] && accepted == nil)
        end(chat)

        // Another reviewer, approval policy or sandbox: no turn, and the message comes back.
        for (step, wrong) in ["start", "resume"].flatMap({ step in
            ["auto_review", "user never", "user on-request dangerFullAccess"].map { (step, $0) }
        }) {
            codex("ask initialize; reply '{}'; ask 'thread??\(step)'; opened \(wrong); ask never")
            chat = start(resuming: step == "start" ? nil : "c1")
            wait { !chat.busy && !running() }
            precondition(
                parameters("turn/start").isEmpty && returned == ["one"] && !chat.ended
                    && chat.items.count == 1)
            precondition(
                chat.items[0].kind == .notice
                    && chat.items[0].text.contains(wrong.split(separator: " ").last!))
            precondition(chat.permission == (wrong == "auto_review" ? .approveForMe : .custom))
        }

        // Each level at the start, as Codex confirms it.
        let levels: [(PermissionMode, String, [String])] = [
            (.readOnly, "user on-request readOnly", ["on-request", "user", "read-only"]),
            (.askForApproval, "user", ["on-request", "user", "workspace-write"]),
            (.approveForMe, "auto_review", ["on-request", "auto_review", "workspace-write"]),
            (.fullAccess, "user never dangerFullAccess", ["never", "user", "danger-full-access"]),
        ]
        func asked(_ values: [String: Any]) -> [String?] {
            ["approvalPolicy", "approvalsReviewer", "sandbox"].map { values[$0] as? String }
        }
        for (level, reply, values) in levels {
            codex(
                "ask initialize; reply '{}'; ask 'thread??start'; opened \(reply); turn t1; finish t1; ask never"
            )
            chat = start(resuming: nil, level)
            wait { !chat.busy }
            precondition(
                asked(parameters("thread/start")[0]) == values && chat.permission == level
                    && texts(chat) == ["one"])
            precondition(parameters("turn/start")[0]["sandboxPolicy"] == nil)
            end(chat)
        }

        // The account's own setting: nothing is asked for, and the report shows.
        codex(
            "ask initialize; reply '{}'; ask 'thread??start'; opened user never; turn t1; finish t1; ask never"
        )
        chat = start(resuming: nil, .account)
        wait { !chat.busy }
        precondition(parameters("thread/start")[0].isEmpty && chat.permission == .custom)
        end(chat)

        // Continued with it: named, because Codex would keep the conversation's last level.
        codex(
            "ask initialize; reply '{}'; ask 'thread??start'; opened user never; ask 'thread??resume'; opened user never; turn t1; finish t1; ask never"
        )
        chat = start("one", resuming: "c1", .account)
        wait { !chat.busy }
        precondition(parameters("thread/start")[0] as? [String: Bool] == ["ephemeral": true])
        precondition(asked(parameters("thread/resume")[0]) == ["never", "user", "workspace-write"])
        precondition(chat.permission == .custom && chat.sessionID == "c1" && texts(chat) == ["one"])
        end(chat)

        // Picked while a turn runs: the message waits for the turn's end, and another chat keeps its level.
        codex(
            #"""
            open; turn t1; text a A; ask never
            """#)
        let second = start()
        wait { texts(second) == ["one", "A"] }
        let turnEnd = folder.appendingPathComponent("turn-end").path
        codex(
            #"""
            open; turn t1; text a A; while [ ! -e '\#(turnEnd)' ]; do IFS= read -t 1 -r line && printf '%s\n' "$line" >> "$log"; done; finish t1
            ask 'turn??start'; refuse no; turn t2; finish t2
            ask 'turn??start'; tell thread/settings/updated '"threadSettings":{"approvalPolicy":"on-request","approvalsReviewer":"user","sandboxPolicy":{"type":"workspaceWrite"}}'
            reply '{"turn":{"id":"t3"}}'; begin t3; took; finish t3; ask never
            """#)
        chat = start()
        wait { texts(chat) == ["one", "A"] }
        chat.setPermission(.readOnly)
        precondition(
            chat.send("two") && chat.permission == .readOnly && second.permission == .askForApproval
        )
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        precondition(parameters("turn/start").count == 1 && chat.undelivered == ["two"])
        FileManager.default.createFile(atPath: turnEnd, contents: nil)
        func sandbox(_ index: Int) -> String? {
            (parameters("turn/start")[index]["sandboxPolicy"] as? [String: Any])?["type"] as? String
        }
        // Refused, so the next message asks for the level again.
        wait { returned == ["two"] && !chat.busy }
        precondition(sandbox(1) == "readOnly" && chat.permission == .readOnly)
        precondition(chat.send("three"))
        wait { !chat.busy }
        precondition(sandbox(2) == "readOnly" && chat.permission == .readOnly)
        // Codex reports another level than the one asked for.
        chat.setPermission(.fullAccess)
        precondition(chat.send("four"))
        wait { !chat.busy }
        precondition(sandbox(3) == "dangerFullAccess" && chat.permission == .askForApproval)
        second.stop()
        end(chat)

        /// AgentPier's reply to a request from Codex, whose number is unchanged.
        func answer(_ number: NSObject) -> [String: Any]? {
            received().last { $0["method"] == nil && $0["id"] as? NSObject == number }
        }
        func result(_ number: NSObject) -> NSDictionary? {
            answer(number)?["result"] as? NSDictionary
        }
        func boxes(_ card: ApprovalRequest?) -> [String] {
            card?.blocks.map { $0.label.isEmpty ? $0.text : "\($0.label): \($0.text)" } ?? []
        }

        // Every kind of request, all open at once, with each button.
        let allowed: [NSDictionary] = [
            ["decision": "accept"], ["decision": "accept"], ["decision": "accept"],
            ["decision": "accept"],
            [
                "permissions": [
                    "network": ["enabled": true],
                    "fileSystem": [
                        "read": NSNull(), "write": ["/plum"], "globScanMaxDepth": 3,
                        "entries": [
                            ["path": ["type": "path", "path": "/plum"], "access": "write"],
                            [
                                "path": ["type": "glob_pattern", "pattern": "/fig/*"],
                                "access": "read",
                            ],
                            [
                                "path": ["type": "special", "value": ["kind": "root"]],
                                "access": "read",
                            ],
                        ],
                    ],
                ], "scope": "turn",
            ],
            ["action": "accept", "content": [:] as [String: Any], "_meta": NSNull()],
            ["action": "accept", "content": [:] as [String: Any], "_meta": NSNull()],
        ]
        let form = "mcpServer/elicitation/request"
        for button in ["Allow", "Always Allow", "Deny"] {
            codex(
                #"""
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
            precondition(
                cards.map(\.title) == [
                    "Allow Codex to run this command?",
                    "Allow Codex to type this into a running command?",
                    "Allow Codex to run this command?",
                    "Allow Codex to change these files?",
                    "Allow Codex to have more access for this turn?",
                    "Allow Codex to use plum: water_plants?", "Allow Codex to use plum?",
                ])
            precondition(
                cards.map(\.reason) == ["Needs it", "", "", "", "For now", "Run it?", "Water now?"])
            precondition(cards.map(\.folder) == ["/x", "/x", "/x", "", "/x", "", ""])
            precondition(
                cards.map(\.suggestions.isEmpty) == [false, true, true, true, true, true, true])
            precondition(
                boxes(cards[0])[0].count == 6000
                    && boxes(cards[0])[0].showingHidden.inParts.joined().hasSuffix(" plum"))
            precondition(boxes(cards[1]) == ["write_stdin 1 plum"])
            precondition(boxes(cards[2]) == ["ls", "Network: plum.example (https)", "Read: /fig"])
            precondition(
                boxes(cards[3]) == [
                    "Add /x/a: new", "Delete /x/b: gone", "Move /x/c to /x/d: moved",
                    "Change /x/e: +1",
                    "Write to this whole folder, possibly until this Codex session ends: /x",
                ])
            precondition(
                boxes(cards[4]) == [
                    "Network: Any address", "Read: /fig/* (pattern)\n/ (the whole Mac)",
                    "Read and write: /plum",
                    "Patterns: Up to 3 folders deep",
                ])
            precondition(
                boxes(cards[5]) == ["Inputs: {\n  \"liters\" : 2\n}"] && boxes(cards[6]).isEmpty)
            precondition(received().allSatisfy { $0["method"] != nil })  // Nothing is allowed by itself.
            // The second one first: each answer goes to its own request.
            for index in [1, 0, 2, 3, 4, 5, 6] {
                if button == "Deny" {
                    chat.deny(cards[index])
                } else {
                    chat.allow(cards[index], always: button != "Allow", answers: nil)
                }
                precondition(!chat.approvals.contains { $0.id == cards[index].id })
            }
            chat.allow(cards[0], always: false, answers: nil)  // Too late.
            wait { !chat.busy }
            let numbers: [NSObject] =
                [0 as NSNumber, "w" as NSString] + (2...6).map { $0 as NSNumber }
            var expected = allowed
            if button == "Always Allow" { expected[0] = ["decision": "acceptForSession"] }
            if button == "Deny" {
                expected =
                    Array(repeating: ["decision": "decline"], count: 4) + [
                        ["permissions": [:] as [String: Any], "scope": "turn"]
                    ]
                    + Array(
                        repeating: ["action": "decline", "content": NSNull(), "_meta": NSNull()],
                        count: 2)
            }
            precondition(zip(numbers, expected).allSatisfy { result($0) == $1 })
            precondition(received().filter { $0["method"] == nil }.count == numbers.count)
            end(chat)
        }

        // What cannot be shown is refused, and the turn goes on.
        let approve = "item/commandExecution/requestApproval"
        let access = "item/permissions/requestApproval"
        let no = #"{"decision":"decline"}"#
        let nothing = #"{"permissions":{},"scope":"turn"}"#
        let declined = #"{"action":"decline","content":null,"_meta":null}"#
        let refused: [(method: String, params: String, reply: String?, notice: String)] = [
            (approve, #""itemId":"i","cwd":"/x""#, no, "a command"),
            (approve, #""itemId":"i","cwd":"/x","kind":"future","command":"ls""#, no, "a command"),
            (
                approve,
                #""itemId":"i","cwd":"/x","command":"ls","additionalPermissions":{"future":true}"#,
                no, "a command"
            ),
            (
                approve, #""itemId":"i","cwd":"/x","command":"ls","networkApprovalContext":{}"#, no,
                "a command"
            ),
            ("item/fileChange/requestApproval", #""itemId":"missing""#, no, "a file change"),
            (
                access,
                #""cwd":"/x","permissions":{"network":null,"fileSystem":{"entries":[{"path":{"type":"special","value":{"kind":"unknown","path":"p"}},"access":"read"}]}}"#,
                nothing, "more access"
            ),
            (
                access, #""cwd":"/x","permissions":{"network":{"enabled":true},"camera":true}"#,
                nothing, "more access"
            ),
            (access, #""cwd":"/x","permissions":{}"#, nothing, "more access"),
            (
                form,
                #""serverName":"plum","mode":"form","_meta":null,"message":"?","requestedSchema":{"type":"object","properties":{"liters":{"type":"number"}}}"#,
                declined, "a form from plum"
            ),
            (
                form,
                #""serverName":"plum","mode":"openaiForm","_meta":null,"message":"?","requestedSchema":{}"#,
                declined, "a form from plum"
            ),
            (
                form,
                #""serverName":"plum","mode":"url","_meta":null,"message":"?","url":"https://plum.example","elicitationId":"e""#,
                declined, "a website for plum: https://plum.example"
            ),
            (
                form,
                #""serverName":"plum","mode":"form","_meta":{"codex_approval_kind":"future"},"message":"?","requestedSchema":{"type":"object","properties":{}}"#,
                declined, "a request from plum"
            ),
            (
                "item/tool/requestUserInput",
                #""itemId":"i","questions":[{"id":"q","header":"","question":"Password?","isOther":true,"isSecret":true,"options":null}]"#,
                nil, "a secret"
            ),
            ("account/chatgptAuthTokens/refresh", #""reason":"unauthorized""#, nil, "the sign-in"),
            ("future/request", #""x":1"#, nil, "future/request"),
        ]
        codex(
            "open; turn t1\n"
                + refused.enumerated().map {
                    "request \(100 + $0.offset) \($0.element.method) '\($0.element.params)'"
                }.joined(separator: "\n")
                + "\nanswered \(99 + refused.count); text a A; finish t1; ask never")
        chat = start()
        wait { !chat.busy }
        precondition(
            chat.approvals.isEmpty && texts(chat).first == "one" && texts(chat).last == "A"
                && chat.items.count == refused.count + 2)
        for (index, expected) in refused.enumerated() {
            let item = chat.items[index + 1]
            let number = (100 + index) as NSNumber
            precondition(item.kind == .notice && item.text.contains(expected.notice), item.text)
            let reply = expected.reply.map {
                try! JSONSerialization.jsonObject(with: Data($0.utf8)) as! NSDictionary
            }
            precondition(
                result(number) == reply && (answer(number)?["error"] == nil) == (reply != nil))
        }
        end(chat)

        // A change that can no longer be shown takes its card away.
        codex(
            #"""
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
        codex(
            """
            open; turn t1; command 1 one; command '"1"' two; command 2 three; command 3 four c2 s1; question q; \(hold)
            tell serverRequest/resolved '"requestId":"1"'; \(hold); finish t1; \(hold)
            tell turn/completed '"turn":{"id":"s1","status":"completed"}' c2; \(hold); exit 0
            """)
        chat = start()
        func open() -> [String] { chat.approvals.map { $0.isQuestion ? "?" : $0.blocks[0].text } }
        wait { open() == ["one", "two", "three", "four", "?"] }
        go()
        wait { open() == ["one", "three", "four", "?"] }
        go()
        wait { open() == ["four", "?"] }
        precondition(!chat.busy)
        go()
        wait { open() == ["?"] }
        precondition(texts(chat) == ["one"])
        go()
        wait { !running() && chat.approvals.isEmpty }
        let asked = "Tea or coffee?\n- Tea\n- Coffee"
        precondition(
            texts(chat) == ["one", asked, "Codex stopped while it waited for your answer."]
                && chat.turn.stopped)
        precondition(received().allSatisfy { $0["method"] != nil })
        end(chat)

        // Stop, and the end of the process during the turn.
        codex(
            "open; turn t1; command 1 one; question q; ask 'turn??interrupt'; command 2 two; answered 2; finish t1 interrupted; ask never"
        )
        chat = start()
        wait { chat.approvals.count == 2 }
        chat.interrupt()
        precondition(chat.approvals.isEmpty)
        wait { !chat.busy && !running() }
        precondition(
            chat.approvals.isEmpty && texts(chat) == ["one", asked] && answer(1 as NSNumber) == nil)
        precondition(result(2 as NSNumber) == ["decision": "decline"])
        codex("open; turn t1; command 1 one; \(hold); exit 1")
        chat = start()
        wait { chat.approvals.count == 1 }
        go()
        wait { !chat.busy && !running() }
        precondition(chat.approvals.isEmpty && chat.turn.stopped)

        // Questions inside answers, shown once: answered during the turn,
        // skipped after it, and closed by a normal message.
        codex(
            """
            open; turn t1; question q; ask 'turn??start'; reply '{"turn":{"id":"t1"}}'; took; question r; finish t1
            turn t2; question s; ask 'turn??start'; reply '{"turn":{"id":"t2"}}'; took; finish t2; ask never
            """)
        chat = start()
        wait { chat.approvals.count == 1 }
        precondition(texts(chat) == ["one"] && chat.approvals[0].isQuestion)
        let card = chat.approvals[0].input["questions"] as! [[String: Any]]
        precondition(card.count == 1 && card[0]["question"] as? String == "Tea or coffee?")
        precondition(
            (card[0]["options"] as! [[String: String]]).map { $0["label"] } == ["Tea", "Coffee"])
        chat.allow(chat.approvals[0], always: false, answers: ["0": "Coffee"])
        wait { !chat.busy }
        precondition(texts(chat) == ["one", asked, "Coffee"] && chat.approvals.count == 1)
        chat.deny(chat.approvals[0])
        wait { chat.approvals.count == 1 }
        precondition(chat.busy && chat.send("water"))
        precondition(chat.approvals.isEmpty)
        wait { !chat.busy }
        precondition(texts(chat) == ["one", asked, "Coffee", asked, "No answer", asked, "water"])
        precondition(chat.items.filter(\.isAnswer).map(\.text) == ["Coffee", "No answer"])
        let messages = parameters("turn/start").map {
            ($0["input"] as! [[String: Any]])[0]["text"] as! String
        }
        precondition(messages == ["one", "Coffee", "No answer", "water"] && accepted == nil)
        end(chat)

        // An answer that did not arrive comes back to the message box. "No answer" does not.
        for ending in [
            "ask never",
            "reply '{\"turn\":{\"id\":\"t1\"}}'; finish t1 failed '{\"message\":\"offline\"}'; ask never",
            "exit 1",
        ] {
            for skip in [false, true] {
                codex("open; turn t1; question q; ask 'turn??start'; \(ending)")
                chat = start()
                wait { chat.approvals.count == 1 }
                if skip {
                    chat.deny(chat.approvals[0])
                } else {
                    chat.allow(chat.approvals[0], always: false, answers: ["0": "Coffee"])
                }
                precondition(chat.undelivered == (skip ? [] : ["Coffee"]))
                precondition(texts(chat) == ["one", asked, skip ? "No answer" : "Coffee"])
                wait { parameters("turn/start").count == 2 }
                if ending == "ask never" { chat.interrupt() }
                wait { !chat.busy }
                precondition(returned == (skip ? [] : ["Coffee"]) && chat.undelivered.isEmpty)
                precondition(
                    texts(chat).contains("No answer") == skip && !texts(chat).contains("Coffee"))
                end(chat)
            }
        }

        // The same card for questions sent as a request, answered by their ids.
        let two =
            #""itemId":"i","questions":[{"id":"q1","header":"","question":"Tea?","isOther":true,"isSecret":false,"options":[{"label":"Yes","description":"Hot"}]},{"id":"q2","header":"","question":"Why?","isOther":true,"isSecret":false,"options":null}]"#
        let input = "item/tool/requestUserInput"
        codex(
            "open; turn t1; request 7 \(input) '\(two)'; request 8 \(input) '\(two)'; request 9 \(input) '\(two)'; answered 7; answered 8; ask 'turn??start'; reply '{\"turn\":{\"id\":\"t1\"}}'; took; finish t1; ask never"
        )
        chat = start()
        wait { chat.approvals.count == 3 }
        let pair = chat.approvals[0].input["questions"] as! [[String: Any]]
        precondition(
            pair.map { $0["question"] as? String } == ["Tea?", "Why?"]
                && (pair[1]["options"] as! [Any]).isEmpty)
        chat.allow(chat.approvals[0], always: false, answers: ["q1": "Yes", "q2": "plum"])
        chat.deny(chat.approvals[0])
        precondition(chat.send("go on") && chat.approvals.isEmpty)
        wait { !chat.busy }
        let both = "Tea?\n- Yes\n\nWhy?"
        precondition(
            texts(chat) == ["one", both, "Tea?: Yes\nWhy?: plum", both, "No answer", both, "go on"])
        precondition(
            chat.items.filter(\.isAnswer).map(\.text) == ["Tea?: Yes\nWhy?: plum", "No answer"])
        precondition(
            result(7 as NSNumber) == [
                "answers": ["q1": ["answers": ["Yes"]], "q2": ["answers": ["plum"]]]
            ])
        for number in [8, 9] {
            precondition(result(number as NSNumber) == ["answers": [:] as [String: Any]])
        }
        end(chat)

        // Each reason to hide Always Allow, one at a time. The first has none.
        let lasting =
            #""availableDecisions":["accept",{"acceptWithExecpolicyAmendment":{"execpolicy_amendment":["a"]}},"cancel"]"#
        let plain = #""itemId":"i","command":"ls","cwd":"/x""#
        codex(
            "open; turn t1\n"
                + [
                    "\(plain),\(lasting)", plain,
                    #"\#(plain),"availableDecisions":["accept","decline","cancel"]"#,
                    #"\#(plain),\#(lasting),"networkApprovalContext":{"host":"plum.example"}"#,
                    #"\#(plain),\#(lasting),"kind":"writeStdin""#,
                ]
                .enumerated().map { "request \($0.offset) \(approve) '\($0.element)'" }.joined(
                    separator: "\n") + "\nask never")
        chat = start()
        wait { chat.approvals.count == 5 }
        precondition(chat.approvals.map(\.suggestions.isEmpty) == [false, true, true, true, true])
        end(chat)

        // A withdrawn request gets no reply, also when its button is still
        // pressed. A message beside an open approval joins the turn.
        codex(
            #"open; turn t1; command 1 one; command 2 two; \#(hold); tell serverRequest/resolved '"requestId":1'; ask 'turn??start'; reply '{"turn":{"id":"t1"}}'; took; text a A; answered 2; finish t1; ask never"#
        )
        chat = start()
        wait { open() == ["one", "two"] }
        let withdrawn = chat.approvals[0]
        go()
        wait { open() == ["two"] }
        chat.allow(withdrawn, always: false, answers: nil)
        chat.deny(withdrawn)
        precondition(chat.send("two") && open() == ["two"])
        wait { texts(chat).contains("A") }
        precondition(
            open() == ["two"] && parameters("turn/start").count == 2 && answer(2 as NSNumber) == nil
        )
        chat.allow(chat.approvals[0], always: false, answers: nil)
        wait { !chat.busy }
        precondition(
            result(2 as NSNumber) == ["decision": "accept"] && answer(1 as NSNumber) == nil
                && returned.isEmpty)
        end(chat)

        checkTab(
            in: folder, codex: codex, wait: wait, go: go, hold: hold, running: running,
            parameters: parameters, received: received)

        // The cards of Claude, and text that must not hide anything.
        func claude(_ tool: String, _ input: [String: Any]) -> ApprovalRequest {
            ApprovalRequest(id: "c", toolName: tool, input: input, suggestions: [])
        }
        let bash = claude("Bash", ["command": "ls", "description": "List"])
        precondition(
            bash.title == "Allow Claude to run this command?" && bash.reason == "List"
                && boxes(bash) == ["ls"])
        precondition(
            claude("WebFetch", ["url": "u"]).title == "Allow Claude to use WebFetch?"
                && claude("Bash", ["command": "ls"]).reason.isEmpty)
        precondition("a\u{202E}b\u{1B}\tc\r\nd".showingHidden == "a\\u{202e}b\\u{1b}\tc\nd")
        let lines = (0..<250).map(String.init).joined(separator: "\n")
        precondition(
            lines.inParts.count == 3 && lines.inParts.joined(separator: "\n") == lines
                && "".inParts == [""])
    }

    /// Codex in a tab: the pause before Allow, subagents, and turns that fail.
    @MainActor
    private static func checkTab(
        in folder: URL, codex: (String) -> Void, wait: (() -> Bool) -> Void, go: () -> Void,
        hold: String,
        running: @escaping () -> Bool, parameters: (String) -> [[String: Any]],
        received: @escaping () -> [[String: Any]]
    ) {
        let days = DaysLog.fileURL
        let accounts = AccountRegistry.accounts
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        defer { (DaysLog.fileURL, AccountRegistry.accounts) = (days, accounts) }
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let store = SessionStore(folder: folder)
        let controller = WorkspaceController(store: store)
        store.open(project)
        func start(_ provider: String = "codex", _ make: ((Draft) -> any AgentChat)? = nil) -> (
            tab: Session, chat: DeferredChat
        ) {
            let agent = AgentID(rawValue: provider)
            let chat = DeferredChat(project: project) {
                make?($0)
                    ?? CodexChat(
                        agent: agent, directory: folder.path, model: nil, effort: nil, prompt: $0,
                        tab: UUID())
            }
            let tab = Session(
                id: UUID(), agent: agent, project: project, preference: LaunchPreference(),
                chat: chat)
            store.add(tab)
            store.add(unstarted(in: project))  // Selected instead.
            precondition(chat.send("one"))
            return (tab, chat)
        }
        func end(_ chat: DeferredChat) {
            chat.stop()
            wait { !running() }
            store.sessions.forEach(store.close)
        }
        func texts(_ chat: DeferredChat) -> [String] { chat.items.map(\.text) }
        func decision(_ number: Int) -> String? {
            (received().last { $0["method"] == nil && $0["id"] as? Int == number }?["result"]
                as? [String: Any])?["decision"] as? String
        }
        /// Shows that the messages before it were handled.
        func mark(_ text: String) -> String {
            #"item completed '{"type":"agentMessage","id":"\#(text)","text":"\#(text)"}'"#
        }
        func waitFor(_ text: String, in chat: DeferredChat) {
            wait { chat.items.contains { $0.text == text } }
        }
        let long = Duration.seconds(-1)
        let short = Duration.milliseconds(-500)

        // Allow counts after a second on screen, Deny at once. A double click
        // allows the first card only.
        codex(
            "open start; turn t1; command 1 one; command 2 two; command 3 three; command 4 four; ask never"
        )
        var (tab, chat) = start()
        wait { chat.approvals.count == 4 }
        var cards = chat.approvals
        chat.allow(cards[0], always: false, answers: nil)  // Not on screen yet.
        for time in [Duration.zero, short] {
            chat.cardShown(cards[0], at: .now + time)
            for always in [false, true] { chat.allow(cards[0], always: always, answers: nil) }
        }
        chat.cardShown(cards[0], at: .now + long)
        chat.cardShown(nil)  // Covered again.
        chat.allow(cards[0], always: false, answers: nil)
        precondition(chat.approvals.count == 4)
        chat.cardShown(cards[0], at: .now + long)
        for _ in 0..<2 { chat.allow(chat.approvals[0], always: false, answers: nil) }
        precondition(chat.approvals.map(\.id) == cards.dropFirst().map(\.id))
        chat.cardShown(cards[1])
        chat.allow(cards[1], always: false, answers: nil)
        chat.deny(cards[1])
        chat.cardShown(cards[2], at: .now + long)
        chat.allow(cards[2], always: true, answers: nil)
        precondition(chat.approvals.map(\.id) == [cards[3].id])
        wait { decision(3) != nil }
        precondition([1, 2, 3, 4].map(decision) == ["accept", "decline", "accept", nil])
        end(chat)

        // A file change that is updated: Allow for the old content does nothing,
        // the new one starts the pause again, and Deny always works. The same
        // content again is no change.
        func change(_ text: String) -> String {
            #""itemId":"f","changes":[{"path":"/x/a","kind":{"type":"add"},"diff":"\#(text)"}]"#
        }
        codex(
            """
            open start; turn t1; item started '{"type":"fileChange","id":"f","changes":[{"path":"/x/a","kind":{"type":"add"},"diff":"old"}]}'
            request 3 item/fileChange/requestApproval '"itemId":"f"'; \(hold)
            tell item/fileChange/patchUpdated '\(change("old"))'; \(mark("same")); \(hold)
            tell item/fileChange/patchUpdated '\(change("new"))'; ask never
            """)
        (tab, chat) = start()
        wait { chat.approvals.count == 1 }
        cards = chat.approvals
        chat.cardShown(cards[0], at: .now + long)
        go()
        waitFor("same", in: chat)
        precondition(chat.approvals[0].shownID == cards[0].shownID)
        go()
        wait { chat.approvals[0].blocks[0].text == "new" }
        precondition(chat.approvals[0].shownID != cards[0].shownID)
        chat.allow(cards[0], always: false, answers: nil)
        chat.allow(chat.approvals[0], always: false, answers: nil)
        chat.cardShown(chat.approvals[0])
        chat.allow(chat.approvals[0], always: false, answers: nil)
        precondition(
            chat.approvals.count == 1 && chat.approvals[0].blocks[0].text == "new"
                && decision(3) == nil)
        chat.deny(cards[0])
        wait { decision(3) == "decline" }
        precondition(chat.approvals.isEmpty)
        end(chat)

        // Subagents keep the tab, and the app behind a closed window, working
        // until the last one ends, also one that a subagent started.
        func sub(_ step: String, _ turn: String, _ thread: String, _ status: String = "completed")
            -> String
        {
            #"tell turn/\#(step) '"turn":{"id":"\#(turn)","status":"\#(status)"}' \#(thread)"#
        }
        codex(
            """
            open start; turn t1; \(sub("started", "s1", "c2")); finish t1; \(sub("completed", "s0", "c2")); \(mark("M")); \(hold)
            \(sub("started", "s2", "c3")); \(sub("completed", "s1", "c2")); \(mark("N")); \(hold); \(sub("completed", "s2", "c3", "interrupted")); ask never
            """)
        (tab, chat) = start()
        for text in ["M", "N"] {
            waitFor(text, in: chat)
            precondition(
                chat.busy && controller.isWorking && store.state(of: tab) == .working
                    && chat.turn.finished == 0)
            go()
        }
        wait { !chat.busy }
        precondition(
            !controller.isWorking && store.state(of: tab) == .finished && chat.turn.finished == 1)
        end(chat)

        // Stop while only a subagent works, with its card open: Codex ends, which
        // ends the command. There is no main turn to interrupt.
        codex(
            "open start; turn t1; \(sub("started", "s1", "c2")); finish t1; command 5 five c2 s1; \(mark("M")); ask never"
        )
        (tab, chat) = start()
        waitFor("M", in: chat)
        precondition(store.state(of: tab) == .needsYou)
        chat.interrupt()
        precondition(
            !chat.busy && chat.approvals.isEmpty && store.state(of: tab) == .stopped
                && chat.turn.finished == 0)
        wait { !running() }
        precondition(
            parameters("turn/interrupt").isEmpty && decision(5) == nil
                && texts(chat) == ["one", "M"])
        codex("open; turn t2; text a A; finish t2; ask never")
        precondition(chat.send("two"))
        wait { !chat.busy }
        precondition(texts(chat) == ["one", "M", "two", "A"] && store.state(of: tab) == .finished)
        end(chat)

        // A message that gets no reply does not end a subagent.
        codex(
            "open start; turn t1; \(sub("started", "s1", "c2")); finish t1; \(mark("M")); ask 'turn??start'; sleep 1; \(mark("N")); \(sub("completed", "s1", "c2")); ask never"
        )
        (tab, chat) = start()
        waitFor("M", in: chat)
        let timeout = CodexChat.replyTimeout
        CodexChat.replyTimeout = .milliseconds(300)
        precondition(chat.send("two"))
        wait { !chat.busy && !running() }
        CodexChat.replyTimeout = timeout
        precondition(
            texts(chat) == ["one", "M", "N", "Codex did not answer."] && tab.chatDraft == "two")
        end(chat)

        // A turn that failed stops its tab, unless a later one ends well while a
        // subagent still works.
        codex(
            """
            open start; turn t1; finish t1 failed '{"message":"offline"}'; turn t2; \(sub("started", "s1", "c2")); finish t2 failed '{"message":"again"}'
            turn t3; finish t3; \(sub("completed", "s1", "c2")); ask never
            """)
        (tab, chat) = start()
        wait { !chat.busy }
        precondition(
            store.state(of: tab) == .stopped && texts(chat) == ["one", "offline"]
                && chat.turn.finished == 0)
        precondition(chat.send("two"))
        waitFor("again", in: chat)
        precondition(chat.busy && chat.send("three"))
        wait { !chat.busy }
        precondition(store.state(of: tab) == .finished)
        end(chat)

        // Codex ends while only a subagent works.
        codex(
            "open start; turn t1; \(sub("started", "s1", "c2")); finish t1; \(mark("M")); \(hold); exit 1"
        )
        (tab, chat) = start()
        waitFor("M", in: chat)
        go()
        wait { !chat.busy && !running() }
        precondition(
            texts(chat) == ["one", "M", "Codex stopped before finishing."]
                && store.state(of: tab) == .stopped && chat.turn.finished == 0)
        end(chat)

        // Codex ends while nothing waits for it: no word about it.
        codex("open start; turn t1; finish t1; \(hold); exit 1")
        (tab, chat) = start()
        wait { !chat.busy }
        go()
        wait { !running() }
        precondition(texts(chat) == ["one"] && !chat.turn.stopped && tab.openCard == nil)
        end(chat)

        // From a saved tab to the process: account, folder, conversation, model
        // and effort. A card marks the tab, and is named before it is lost.
        let home = folder.appendingPathComponent("account").path
        AccountRegistry.accounts += [
            AccountConfig(id: "check-codex", provider: .codex, label: "Check", home: home)
        ]
        codex(
            "printf '{\"home\":\"%s\",\"folder\":\"%s\"}\\n' \"$CODEX_HOME\" \"$(pwd -P)\" >> \"$log\"; ask initialize; reply '{}'; ask 'thread??start'; opened auto_review; ask 'thread??resume'; opened auto_review; turn t1; question q; command 1 one c2 s1; finish t1; ask never"
        )
        let saved = SavedTab(
            id: UUID(), project: project.path, agent: AgentID(rawValue: "check-codex"), model: "m7",
            effort: "low", conversation: "c9")
        tab = controller.session(for: saved, in: project, text: "")
        chat = tab.chat
        store.add(tab)
        chat.restored(Loaded(name: "plum\nmore"))
        precondition(chat.send("one") && tab.openCard == nil)
        wait { !chat.busy }
        let process = received()[0]
        let turn = parameters("turn/start")[0]
        precondition(process["home"] as? String == home)
        // The account's level, not the conversation's last one.
        precondition(
            chat.permission == .approveForMe
                && parameters("thread/resume")[0]["approvalsReviewer"] as? String == "auto_review")
        precondition(
            process["folder"] as? String == realpath(folder.path, nil).map { String(cString: $0) })
        precondition(
            parameters("thread/resume")[0]["threadId"] as? String == "c9"
                && parameters("thread/start") as? [[String: Bool]] == [["ephemeral": true]])
        precondition(turn["model"] as? String == "m7" && turn["effort"] as? String == "low")
        precondition(store.state(of: tab) == .needsYou && !controller.isWorking)
        precondition(
            tab.openCard
                == "Check is waiting for an answer to its question in “plum”, with 1 more behind it."
        )
        end(chat)

        // Claude has the pause too. It works while it asks, so its card needs no name.
        let fake = Fake()
        (tab, chat) = start("claude-personal") { _ in fake }
        fake.approvals = [ApprovalRequest(id: "c", toolName: "Bash", input: [:], suggestions: [])]
        chat.cardShown(fake.approvals[0])
        chat.allow(fake.approvals[0], always: false, answers: nil)
        precondition(fake.allowed == 0 && tab.openCard == nil)
        chat.cardShown(fake.approvals[0], at: .now + long)
        chat.allow(fake.approvals[0], always: false, answers: nil)
        // A question needs an answer first, so it has no pause.
        chat.allow(
            ApprovalRequest(
                id: "q", toolName: ApprovalRequest.question, input: [:], suggestions: []),
            always: false, answers: [:])
        precondition(fake.allowed == 2)

        // Typed text stays as it is, also when it passes a choice. What was
        // entered last counts.
        var answers = QuestionAnswers()
        for text in ["T", "Tea", "Tea ", "Tea with milk "] {
            answers.type(text, for: "q")
            precondition(
                answers.typed["q"] == text && answers["q"] == text && answers.chosen["q"] == nil)
        }
        answers.choose("Tea", for: "q", multiple: false)
        answers.type("", for: "q")  // The emptied field reports itself.
        precondition(answers["q"] == "Tea" && answers.typed["q"] == nil)
        answers.choose("Coffee", for: "q", multiple: false)
        precondition(answers["q"] == "Coffee")
        answers.type("Water", for: "q")
        precondition(
            answers["q"] == "Water" && answers.chosen["q"] == nil && answers["other"] == nil)
        for label in ["Milk, warm", "Sugar", "Ice", "Sugar"] {
            answers.choose(label, for: "q", multiple: true)
        }
        precondition(answers["q"] == "Milk, warm, Ice")
        answers.type(" ", for: "q")
        precondition(answers["q"] == nil)
    }

    /// Blocked tabs and the new chat, without a window. Nothing is sent.
    @MainActor
    private static func checkWorkspace() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let agent = AgentID.allCases.last!
        let reason = WorkspaceController.blockedText
        let started = SavedTab(
            id: UUID(), project: project.path, agent: agent, model: "m", effort: "high",
            conversation: "c1")
        let unstarted = SavedTab(id: UUID(), project: project.path, agent: agent)
        let store = SessionStore(folder: folder)
        store.open(project)
        let free = WorkspaceController(store: store)
        let blocked = WorkspaceController(store: store, blocked: [started.id, unstarted.id])

        let chat = blocked.session(for: started, in: project, text: "keep")
        chat.chat.restored(Loaded())
        precondition(!chat.chat.send("x") && !chat.chat.started && chat.chatDraft == "keep")
        precondition(chat.chat.items.last!.text == reason && !chat.usable)
        let composer = blocked.session(for: unstarted, in: project, text: "keep")
        precondition(composer.setup!.errorMessage == reason && !composer.usable)
        do {
            try composer.setup!.onLaunch!(
                LaunchRequest(agent: agent, project: project, model: nil, effort: nil, prompt: "x"))
            preconditionFailure("ran beside a leftover agent")
        } catch { precondition(error.localizedDescription == reason) }
        precondition(!composer.chat.started && composer.setup!.prompt == "keep")

        let old = free.session(for: started, in: project, text: "unsent")
        precondition(old.usable && free.session(for: unstarted, in: project, text: "").usable)
        store.add(old)
        free.newChat(from: old)
        let new = store.selected!
        precondition(
            new !== old && store.sessions.count == 2 && new.project == project && new.agent == agent
        )
        precondition(
            new.saved.model == "m" && new.saved.effort == "high" && new.setup!.prompt == "unsent")
        precondition(old.chatDraft.isEmpty && !new.chat.started && !new.busy && !old.chat.started)

        // Permission, model and effort of every tab come back, from the file as well.
        for agent in [
            AgentID.allCases.first { $0.provider == .claude }!,
            AgentID.allCases.first { $0.provider == .codex }!,
        ] {
            let modes = PermissionMode.offered(for: agent.provider)
            for mode in modes {
                for conversation in ["c2", nil] {
                    let tab = SavedTab(
                        id: UUID(), project: project.path, agent: agent, model: "m", effort: "high",
                        permission: mode.rawValue, conversation: conversation)
                    let read = try! JSONDecoder().decode(
                        SavedTab.self, from: JSONEncoder().encode(tab))
                    let session = free.session(for: read, in: project, text: "")
                    precondition(
                        (session.setup?.permission ?? session.chat.permission) == mode
                            && session.saved == tab, "\(mode) \(session.saved)")
                }
            }
            // A pick in either kind of tab is saved with it.
            for conversation in ["c2", nil] {
                let session = free.session(
                    for: SavedTab(
                        id: UUID(), project: project.path, agent: agent, conversation: conversation),
                    in: project, text: "")
                if let setup = session.setup {
                    setup.selectPermission(modes.last!)
                } else {
                    session.chat.setPermission(modes.last!)
                }
                precondition(session.saved.permission == modes.last!.rawValue)
            }
            // The next new chat starts with the choices picked last. A reopened one keeps its own.
            let first = ComposerModel(agent: agent, project: project)
            precondition(first.permission == modes.last!)
            first.selectPermission(modes[1])
            first.selectEffort("high")
            let next = ComposerModel(
                agent: agent,
                project: Project(path: "/nonexistent/other", lastOpened: nil, isFavorite: false))
            precondition(
                next.permission == modes[1] && next.store.preference(for: agent).effort == "high")
            let kept = free.session(
                for: SavedTab(
                    id: UUID(), project: project.path, agent: agent, permission: modes[2].rawValue),
                in: project, text: "")
            precondition(kept.setup!.permission == modes[2])
        }
        // A name from a later version, or none, is the account's setting.
        precondition(
            PermissionMode(saved: "later", for: .claude) == nil
                && PermissionMode(saved: nil, for: .codex) == nil)
        precondition(
            PermissionMode.account.saved(for: .codex) == nil
                && PermissionMode.custom.saved(for: .codex) == nil)
    }

    /// Which past conversations are listed, with made-up files and a stub of Codex.
    @MainActor
    private static func checkPast() {
        let manager = FileManager.default
        let folder = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try! manager.createDirectory(at: folder, withIntermediateDirectories: true)
        let accounts = AccountRegistry.accounts
        defer {
            AccountRegistry.accounts = accounts
            try? manager.removeItem(at: folder)
        }
        func directory(_ path: String) -> URL {
            let url = folder.appendingPathComponent(path)
            try! manager.createDirectory(at: url, withIntermediateDirectories: true)
            return url
        }
        func fails(_ body: () throws -> Void) -> String? {
            do {
                try body()
                return nil
            } catch { return error.localizedDescription }
        }

        // Ages, seen on Wednesday 2026-07-15 at 12:00.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = try! Date("2026-07-15T12:00:00Z", strategy: .iso8601)
        let minute = 60.0
        let hour = 3600.0
        let day = 86400.0
        func age(_ seconds: Double, at now: Date = now) -> String {
            RelativeTime.age(now.addingTimeInterval(-seconds), now: now, calendar: calendar)
        }
        precondition(
            [0, 5 * minute, 2 * hour, day].map { age($0) } == ["Now", "5m", "2h", "Yesterday"])
        let style = Date.FormatStyle(timeZone: calendar.timeZone)
        precondition(
            age(3 * day) == now.addingTimeInterval(-3 * day).formatted(style.weekday(.abbreviated)))
        precondition(
            age(21 * day).contains("24") && !age(21 * day).contains("2026")
                && age(730 * day).contains("2024"))
        precondition(
            age(2 * hour, at: now.addingTimeInterval(-11 * hour)) == "2h" && age(-minute) == "Now")

        // Claude. The folder names of its own say nothing here.
        let home = directory("claude")
        let agent = AgentID(rawValue: "a")
        let a = directory("p/a")
        let dash = directory("p/a-b")
        let slash = directory("p/a/b")
        AccountRegistry.accounts = [
            AccountConfig(id: "a", provider: .claude, label: "First", home: home.path)
        ]
        func user(
            _ text: String, _ cwd: URL, at time: String = "2026-07-01T10:00:00.000Z",
            _ extra: String = ""
        ) -> String {
            #"{"type":"user","cwd":"\#(cwd.path)","timestamp":"\#(time)",\#(extra)"message":{"content":"\#(text)"}}"#
        }
        func answer(
            _ cwd: URL, at time: String = "2026-07-01T10:01:00.000Z", model: String = "m1",
            _ extra: String = ""
        ) -> String {
            #"{"type":"assistant","cwd":"\#(cwd.path)","timestamp":"\#(time)",\#(extra)"message":{"model":"\#(model)","content":[{"type":"text","text":"ok"}]}}"#
        }
        @discardableResult
        func write(_ lines: [String], in place: String = "x", name: String? = nil) -> String {
            let id = name ?? UUID().uuidString.lowercased()
            try! Data(lines.joined(separator: "\n").utf8).write(
                to: directory("claude/projects/\(place)").appendingPathComponent("\(id).jsonl"))
            return id
        }
        func list(_ project: URL, archived: Set<String> = []) -> [PastConversation] {
            try! PastReader.claude(agent, home: home, folder: project.path, archived: archived)
        }
        precondition(list(a).isEmpty)  // Never used.

        let given = write([
            user("one", a), answer(a), #"{"type":"custom-title","customTitle":"Mine"}"#,
            #"{"type":"ai-title","aiTitle":"Its"}"#,
        ])
        let named = write([
            user("one", a), #"{"type":"ai-title","aiTitle":"Old"}"#,
            #"{"type":"ai-title","aiTitle":"Its"}"#, answer(a),
        ])
        // It moved to a subfolder later. Then the file changed without a new message.
        let plain = write([
            user(#"\n first \nsecond"#, a),
            answer(slash, at: "2026-07-02T10:00:00.000Z", model: "m2", #""effort":"high","#),
            user("<command-name>/exit</command-name>", a, at: "2026-07-09T10:00:00Z"),
            answer(a, at: "2026-07-09T10:00:01Z", model: "<synthetic>"), #"{"type":"last-prompt"}"#,
        ])
        // Damaged, cut off and unknown lines.
        let damaged = write([
            "no json", #"{"type":"future","cwd":7}"#, user("damaged", a), answer(a),
            #"{"type":"assistant","mess"#,
        ])
        write(["no json", "{"])
        write([])
        // Not listed: no answer, only an error for an answer, no message, a subagent.
        write([user("no answer", a)])
        write([user("signed out", a), answer(a, model: "<synthetic>")])
        write([user("meta", a, #""isMeta":true,"#), answer(a)])
        write([user("sub", a, #""isSidechain":true,"#), answer(a, #""isSidechain":true,"#)])
        write([user("sub", a), answer(a)], name: "agent-1234")
        write([user("sub", a), answer(a)], in: "x/\(given)/subagents")
        // Claude would store both under the same name.
        let inDash = write([user("dash", dash), answer(dash)])
        let inSlash = write([user("slash", slash), answer(slash)])

        let found = Dictionary(uniqueKeysWithValues: list(a).map { ($0.id, $0) })
        precondition(Set(found.keys) == [given, named, plain, damaged])
        precondition(
            [given, named, plain, damaged].map { found[$0]!.title } == [
                "Mine", "Its", "first", "damaged",
            ])
        precondition(found[plain]!.last == (try! Date("2026-07-02T10:00:00Z", strategy: .iso8601)))
        precondition(
            found[plain]!.model == "m2" && found[plain]!.effort == "high"
                && found[given]!.effort == nil)
        precondition(list(dash).map(\.id) == [inDash] && list(slash).map(\.id) == [inSlash])
        // The title is the same as in the tab.
        let file = home.appendingPathComponent("projects/x/\(plain).jsonl")
        precondition(parseClaude(try! Data(contentsOf: file)).name?.firstLine == "first")

        // A link and other letters lead to the same folder.
        let link = folder.appendingPathComponent("link")
        try! manager.createSymbolicLink(at: link, withDestinationURL: dash)
        precondition(list(link).map(\.id) == [inDash])
        let upper = folder.appendingPathComponent("P/A-B")
        if manager.fileExists(atPath: upper.path) {
            precondition(list(upper).map(\.id) == [inDash])
        }
        write([user("by link", link), answer(link)])
        precondition(list(dash).count == 2)

        // The account's own folder may be a link too.
        let linked = directory("linked")
        try! manager.createSymbolicLink(
            at: linked.appendingPathComponent("projects"),
            withDestinationURL: home.appendingPathComponent("projects"))
        let shared = try! PastReader.claude(
            AgentID(rawValue: "b"), home: linked, folder: slash.path, archived: [])
        precondition(shared.map(\.key) == ["b \(inSlash)"])

        // A new message, then the archive mark of the Claude app, and without it again.
        write(
            [user("dash", dash), answer(dash, at: "2026-07-03T10:00:00.000Z"), "{}"], name: inDash)
        precondition(
            list(dash).first { $0.id == inDash }!.last
                == (try! Date("2026-07-03T10:00:00Z", strategy: .iso8601)))
        let mark = directory("app/one/two").appendingPathComponent("local_1.json")
        for (time, archived) in [(1.0, true), (2, false)] {
            try! Data(
                #"{"sessionId":"local_1","cliSessionId":"\#(inSlash)","title":"\"isArchived\":true","isArchived":\#(archived)}"#
                    .utf8
            ).write(to: mark)
            try! manager.setAttributes(
                [.modificationDate: Date(timeIntervalSince1970: time)], ofItemAtPath: mark.path)
            let marks = PastReader.archivedInClaudeApp(folder.appendingPathComponent("app"))
            precondition(
                marks == (archived ? [inSlash] : [])
                    && list(slash, archived: marks).isEmpty == archived)
        }
        precondition(PastReader.archivedInClaudeApp(folder.appendingPathComponent("none")).isEmpty)

        // An account whose folder cannot be read is a failure; one odd folder in it is not.
        let projects = home.appendingPathComponent("projects")
        try! manager.setAttributes(
            [.posixPermissions: 0], ofItemAtPath: projects.appendingPathComponent("x").path)
        precondition(list(a).isEmpty)
        try! manager.setAttributes(
            [.posixPermissions: 0o700], ofItemAtPath: projects.appendingPathComponent("x").path)
        try! manager.setAttributes([.posixPermissions: 0], ofItemAtPath: projects.path)
        precondition(
            fails { _ = try PastReader.claude(agent, home: home, folder: a.path, archived: []) }
                != nil)
        try! manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: projects.path)

        // Codex: the index first, then the full list, which knows of one more.
        let codex = AgentID(rawValue: "c")
        let stub = folder.appendingPathComponent("codex-stub")
        let log = folder.appendingPathComponent("log")
        func install(_ script: String) {
            try! Data("#!/bin/sh\necho $$ >> '\(log.path)'\n\(script)\n".utf8).write(
                to: stub, options: .atomic)
            try! manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: stub.path)
        }
        func thread(_ id: String, _ cwd: URL, _ more: String = "") -> String {
            #"{"id":"\#(id)","cwd":"\#(cwd.path)","preview":"hello\nyou","recencyAt":1000,"updatedAt":2000,"name":null,"parentThreadId":null\#(more)}"#
        }
        func serve(index: [String], full: [String]) -> String {
            #"""
            while IFS= read -r line; do
              id=$(printf '%s' "$line" | sed -E 's/.*"id":([0-9]+).*/\1/')
              case "$line" in
                *turns*none*|*none*turns*) result='{"data":[{"items":[{"type":"userMessage"}]}]}' ;;
                # Stopped before it wrote text: only the full view has the tool.
                *turns*tool*|*tool*turns*) case "$line" in
                    *full*) result='{"data":[{"items":[{"type":"userMessage"},{"type":"fileChange"}]}]}' ;;
                    *) result='{"data":[{"items":[{"type":"userMessage"}]}]}' ;;
                    esac ;;
                *turns*) result='{"data":[{"items":[{"type":"userMessage"},{"type":"agentMessage"}]}]}' ;;
                *useStateDbOnly*) result='{"data":[\#(index.joined(separator: ","))]}' ;;
                *sourceKinds*) result='{"data":[\#(full.joined(separator: ","))]}' ;;
                *initialized*) continue ;;
                *) result='{}' ;;
              esac
              printf '{"id":%s,"result":%s}\n' "$id" "$result"
            done
            """#
        }
        let one = thread("one", link, #","model":"g","reasoningEffort":"low""#)
        let named2 = #","name":"Named""#
        install(
            serve(
                index: [one, thread("else", a), thread("none", dash)],
                full: [
                    one,
                    thread("two", dash).replacingOccurrences(of: #","name":null"#, with: named2),
                    thread("sub", dash).replacingOccurrences(
                        of: #""parentThreadId":null"#, with: #""parentThreadId":"one""#),
                    thread("none", dash), thread("tool", dash),
                ]))
        func run(timeout: TimeInterval = 10, _ first: ([PastConversation]) -> Void = { _ in })
            throws -> [PastConversation]
        {
            try PastReader.codex(codex, path: stub.path, folder: dash.path, timeout: timeout, first)
        }
        var first: [String] = []
        let threads = try! run { first = $0.map(\.id) }
        precondition(
            first == ["one"] && threads.map(\.id) == ["one", "two", "tool"]
                && threads.map(\.title) == ["hello", "Named", "hello"])
        precondition(
            threads[0].last == Date(timeIntervalSince1970: 1000) && threads[0].model == "g"
                && threads[0].effort == "low" && threads[1].model == nil)

        // It cannot start, ends at once, or never answers. No process stays.
        precondition(
            fails {
                _ = try PastReader.codex(codex, path: "/nonexistent/codex", folder: dash.path) {
                    _ in
                }
            } != nil)
        install("exit 1")
        for _ in 0..<5 { precondition(fails { _ = try run() }?.isEmpty == false) }
        install("exec sleep 60")
        let start = Date()
        precondition(
            fails { _ = try run(timeout: 0.5) } == "Codex app-server did not respond in time."
                && Date().timeIntervalSince(start) < 5)
        usleep(300_000)
        for line in try! String(contentsOf: log, encoding: .utf8).split(separator: "\n") {
            precondition(kill(pid_t(line)!, 0) != 0 || line == "\(getpid())", "codex stayed behind")
        }

        checkPastLists()
    }

    /// The lists of several accounts: one fails, one was removed, and changes meanwhile.
    @MainActor
    private static func checkPastLists() {
        AccountRegistry.accounts = [
            AccountConfig(id: "a", provider: .claude, label: "First"),
            AccountConfig(id: "c", provider: .codex, label: "Second"),
        ]
        final class Source: @unchecked Sendable {
            let lock = NSLock()
            var calls: [String] = [], times = ["one": 1.0, "two": 2], broken = true
        }
        let source = Source()
        let past = PastConversations { agent, folder, first in
            let (times, broken) = source.lock.withLock {
                source.calls.append("\(agent.rawValue) \(folder)")
                return (source.times, source.broken)
            }
            if agent.rawValue == "c" {
                first([
                    PastConversation(
                        id: "index", agent: agent, title: "t", last: Date(timeIntervalSince1970: 3))
                ])
                try await Task.sleep(for: .milliseconds(30))
                if broken { throw ProcessError.timedOut("Codex app-server") }
                return []
            }
            return times.map {
                PastConversation(
                    id: $0.key, agent: agent, title: $0.key,
                    last: Date(timeIntervalSince1970: $0.value))
            }
        }
        func calls() -> Int { source.lock.withLock { source.calls.count } }
        func wait(until done: () -> Bool) {
            let end = Date().addingTimeInterval(10)
            while !done() {
                precondition(Date() < end, "timed out")
                RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
            }
        }
        let a = Project(path: "/x/a", lastOpened: nil, isFavorite: false)
        let b = Project(path: "/x/b", lastOpened: nil, isFavorite: false)
        func ids(_ project: Project, except open: Set<String> = []) -> [String] {
            past.conversations(in: project, except: open).map(\.id)
        }

        // Ten requests are one round, and ten more while it runs are a second one.
        for _ in 0..<10 { past.refresh(a) }
        wait { calls() == 2 }
        for _ in 0..<10 { past.refresh(a) }
        wait { !past.failures(in: a).isEmpty && ids(a).count == 3 }
        precondition(
            ids(a) == ["index", "two", "one"] && ids(a, except: ["a two"]) == ["index", "one"]
                && ids(b).isEmpty)
        precondition(
            past.failures(in: a) == [
                "Can't read the conversations of Second. Codex app-server did not respond in time."
            ])
        wait { past.isIdle }
        precondition(calls() == 4)

        // Later all accounts can be read. The full list removes what the index had.
        source.lock.withLock {
            source.broken = false
            source.times["one"] = 9
        }
        past.refresh(a)
        past.refresh(b)
        wait { past.isIdle }
        precondition(
            ids(a) == ["one", "two"] && ids(b) == ["one", "two"] && past.failures(in: a).isEmpty)

        // A removed account is not read.
        AccountRegistry.accounts.removeFirst()
        source.lock.withLock { source.calls = [] }
        past.refresh(a)
        wait { past.isIdle }
        precondition(source.calls == ["c /x/a"])
    }

    /// Opening past conversations. Nothing is sent, and no main queue runs here.
    @MainActor
    private static func checkPastTabs() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let agent = AgentID.allCases.last!
        let store = SessionStore(folder: folder)
        let controller = WorkspaceController(store: store)
        store.open(project)
        func past(_ id: String, model: String? = nil) -> PastConversation {
            PastConversation(
                id: id, agent: agent, title: "secret title", last: Date(), model: model,
                effort: model.map { _ in "low" })
        }
        func new(_ text: String) -> Session {
            let tab = controller.session(
                for: SavedTab(id: UUID(), project: project.path, agent: AgentID.allCases[0]),
                in: project, text: text)
            store.add(tab)
            return tab
        }

        // Twice is one tab, with its own account, folder, model and effort.
        controller.open(past("c1", model: "m"), in: project)
        let tab = store.selected!
        controller.open(past("c1"), in: project)
        precondition(
            store.sessions.count == 1 && tab.saved.conversation == "c1" && tab.agent == agent
                && tab.project == project)
        precondition(
            tab.saved.model == "m" && tab.saved.effort == "low" && !tab.chat.started && !tab.busy)
        precondition(store.openConversations == [past("c1").key])

        // An unused tab in front is taken, in its place. One with text is not.
        let unused = new("")
        _ = new("words")
        store.select(unused)
        controller.open(past("c2"), in: project)
        precondition(
            store.sessions.map(\.saved.conversation) == ["c1", "c2", nil]
                && store.selected!.saved.model == nil)
        store.select(store.sessions[2])
        controller.open(past("c3"), in: project)
        precondition(
            store.sessions.map(\.saved.conversation) == ["c1", "c2", nil, "c3"]
                && store.sessions[2].setup!.prompt == "words")

        // A tab that came back is selected, and keeps its text.
        tab.chatDraft = "unsent"
        store.close(tab)
        controller.reopenTab()
        let back = store.selected!
        store.select(store.sessions[0])
        controller.open(past("c1"), in: project)
        precondition(
            store.selected === back && back.chatDraft == "unsent"
                && store.sessions.filter { $0.saved.conversation == "c1" }.count == 1)

        // A closed one brings its text, and does not come back twice.
        store.close(back)
        controller.open(past("c1", model: "newer"), in: project)
        precondition(
            store.selected!.chatDraft == "unsent" && store.selected!.id == back.id
                && store.selected!.saved.model == "newer")
        precondition(!store.canReopen)

        // The same conversation of another account is another one.
        let copy = PastConversation(
            id: "c1", agent: AgentID.allCases[0], title: "copy", last: Date())
        controller.open(copy, in: project)
        precondition(store.selected!.agent == copy.agent && store.selected!.id != back.id)
        store.close(store.selected!)
        store.close(store.sessions.first { $0.id == back.id }!)
        controller.open(copy, in: project)
        precondition(
            store.selected!.agent == copy.agent && store.selected!.id != back.id && store.canReopen)

        // Models come from Claude's own reply; "default" only marks one of them.
        func reply(_ latest: String, older: [String]) -> ModelCatalog {
            func name(_ version: String) -> String { "claude-opus-" + version }
            let current: [[String: Any]] = [
                [
                    "value": "default", "resolvedModel": name(latest),
                    "supportedEffortLevels": ["low", "high"],
                ],
                [
                    "value": "opus", "resolvedModel": name(latest), "displayName": "Opus \(latest)",
                    "supportedEffortLevels": ["low", "high"],
                ],
            ]
            return ClaudeProvider.parse([
                "claude_code_version": "9.9",
                "models": current
                    + older.map {
                        [
                            "value": name($0), "resolvedModel": name($0),
                            "displayName": "Opus \($0)", "overflow": true,
                        ]
                    },
            ])!
        }
        let listed = reply("9-1", older: ["9"])
        precondition(
            listed.models.map(\.id) == ["claude-opus-9-1", "claude-opus-9"]
                && listed.source == .live && listed.agentVersion == "9.9")
        precondition(
            listed.models.map(\.isProviderDefault) == [true, false]
                && listed.models.map { $0.isOlder == true } == [false, true])
        precondition(
            listed.model("opus")?.id == "claude-opus-9-1"
                && listed.model("opus[1m]")?.displayName == "Opus 9-1 (1M)")
        precondition(
            listed.model("claude-opus-8") == nil
                && listed.defaultModelEfforts.map(\.id) == ["low", "high"])
        precondition(
            ClaudeProvider.parse([:]) == nil
                && ClaudeProvider.parse(["models": [["value": "default"]]]) == nil)

        // A family name becomes the exact version once. After a release, the choice stays.
        precondition(
            ["opus", "opus[1m]", "claude-opus-9", "sonnet"].map(listed.exactID)
                == ["claude-opus-9-1", "claude-opus-9-1[1m]", "claude-opus-9", "sonnet"])
        let released = reply("9-2", older: ["9-1", "9"])
        precondition(
            released.exactID("claude-opus-9-1") == "claude-opus-9-1"
                && released.model("claude-opus-9-1")?.isOlder == true)

        // Picks count for the account in every project, and a mode of the other agent is none.
        let (work, other) = (
            AgentID.allCases.first { $0.provider == .claude }!, AgentID(rawValue: "o")
        )
        var saved = PreferencesData()
        saved.pick(model: "5-6", for: work)
        saved.pick(effort: "high", for: work)
        precondition(saved.preference(for: work) == LaunchPreference(model: "5-6", effort: "high"))
        precondition(
            saved.preference(for: other) == LaunchPreference() && saved.permission(for: work) == nil
        )
        saved.pick(model: nil, for: work)
        precondition(saved.preference(for: work) == LaunchPreference(model: nil, effort: "high"))
        for mode in PermissionMode.offered(for: .claude) {
            saved.pick(permission: mode, for: work)
            precondition(saved.permission(for: work) == mode)
        }
        saved.pick(permission: .fullAccess, for: work)
        precondition(saved.permission(for: work) == nil)

        // The long context of the account's default stays.
        precondition(
            ClaudeProvider.withContext("claude-opus-5-5", default: "opus[1m]")
                == "claude-opus-5-5[1m]")
        precondition(
            ["opus", "sonnet[1m]", nil].allSatisfy {
                ClaudeProvider.withContext("claude-opus-5-5", default: $0) == "claude-opus-5-5"
            })
        store.save()
        precondition(
            !(try! String(
                contentsOf: folder.appendingPathComponent("sessions.json"), encoding: .utf8))
                .contains("secret"))
    }

    /// What ⌘K finds, in which order, which row is chosen, and opening it.
    @MainActor
    private static func checkSearch() {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let accounts = AccountRegistry.accounts
        defer { AccountRegistry.accounts = accounts }
        AccountRegistry.accounts = [
            AccountConfig(id: "a", provider: .claude, label: "First"),
            AccountConfig(id: "c", provider: .codex, label: "Second"),
        ]
        let first = AgentID.allCases[0]
        func project(_ name: String) -> Project {
            let url = root.appendingPathComponent(name)
            try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            return Project(path: url.path, lastOpened: nil, isFavorite: false)
        }
        let api = project("api")
        let card = project("rate-card")
        let other = project("not-added")
        let titles = [
            api.path: ["Tune rate limits", "Übersicht", "a*b [x] c\\d 🎉", "Open one"]
                + (1...12).map { "Old \($0)" },
            card.path: ["Why so gRATEful?"], other.path: ["rate elsewhere"],
        ]
        let gate = OSAllocatedUnfairLock(initialState: false)
        let past = PastConversations { agent, folder, _ in
            if agent.rawValue == "c" { throw ProcessError.timedOut("Codex app-server") }
            while !gate.withLock({ $0 }) { try await Task.sleep(for: .milliseconds(5)) }
            return (titles[folder] ?? []).enumerated().map {
                // The later in the list, the older. The one of the other project is the newest.
                PastConversation(
                    id: $1, agent: agent, title: $1,
                    last: Date(timeIntervalSince1970: folder == api.path ? 1000 - Double($0) : 2000)
                )
            }
        }
        func wait(until done: () -> Bool) {
            let end = Date().addingTimeInterval(10)
            while !done() {
                precondition(Date() < end, "timed out")
                RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
            }
        }
        let store = SessionStore(folder: root)
        let controller = WorkspaceController(store: store, past: past)
        func names(_ palette: SearchPalette, _ title: String?) -> [String]? {
            palette.sections.first { $0.title == title }?.entries.map(\.name)
        }
        func headings(_ palette: SearchPalette) -> [String] {
            palette.sections.map { $0.title ?? $0.note! }
        }
        func search(_ text: String, in scope: Project? = nil) -> SearchPalette {
            let palette = SearchPalette(store: store, past: past, scope: scope)
            palette.query = text
            return palette
        }

        // Without projects, only what works.
        precondition(
            names(search(""), "Actions") == ["Add project"] && headings(search("")) == ["Actions"])

        [card, api].forEach { store.open($0) }
        // The second request comes while the first one runs, and is not lost.
        past.refresh(all: [api])
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.05))
        past.refresh(all: store.projects)
        // Still being read: said once, and the chosen row stays when the rest comes.
        let early = search("rate")
        let none = search("limits")
        let all = search("")
        precondition(
            headings(early) == ["Past conversations", "Projects", "Actions"]
                && early.sections[0].note != nil && early.sections[0].entries.isEmpty)
        precondition(
            early.chosenEntry?.name == "rate-card" && none.chosenEntry == nil
                && all.chosenEntry?.name == "rate-card")
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.05))
        precondition(past.isReading(store.projects))  // Also for one that was being read before.
        gate.withLock { $0 = true }
        wait { !past.isReading(store.projects) }
        wait { none.chosenEntry != nil && all.sections.count == 3 }
        precondition(
            early.chosenEntry?.name == "rate-card" && none.chosenEntry?.name == "Tune rate limits"
                && all.chosenEntry?.name == "rate-card")
        // The account that fails is named once for both projects.
        precondition(
            early.failures == [
                "Can't read the conversations of Second. Codex app-server did not respond in time."
            ])

        // Any case, inside a word, newest first, from all listed projects and no other.
        for text in ["rate", "RATE", "  rate\n"] {
            precondition(headings(search(text)) == ["Past conversations", "Projects", "Actions"])
            precondition(
                names(search(text), "Past conversations") == [
                    "Why so gRATEful?", "Tune rate limits",
                ] && names(search(text), "Projects") == ["rate-card"])
        }
        precondition(search("rate").chosenEntry?.name == "Why so gRATEful?")
        precondition(search("api").sections.map(\.title) == ["Projects", "Actions"])
        precondition(names(search("uber"), "Past conversations") == ["Übersicht"])
        for sign in ["*", "[", "\\", "🎉", "[x] c\\d"] {
            precondition(names(search(sign), "Past conversations") == ["a*b [x] c\\d 🎉"])
        }
        precondition(names(search("old"), "Past conversations") == (1...12).map { "Old \($0)" })
        let bold = search("RATE")
        let title = "Tune rate limits"
        precondition(title[bold.match(in: title)!] == "rate")

        // Without text, the latest ten.
        precondition(
            names(search(""), "Past conversations")!.count == 10
                && headings(search("")) == ["Past conversations", "Projects", "Actions"])
        // Nothing found: the actions stay, and none is chosen until the user moves there.
        let nothing = search("nowhere")
        precondition(headings(nothing) == ["No results", "Actions"] && nothing.chosenEntry == nil)
        nothing.move(1)
        precondition(nothing.chosenEntry?.name == "New session")
        nothing.move(-1)
        precondition(nothing.chosenEntry?.name == "Add project")
        precondition(
            headings(search("TERMINAL")) == ["Actions"]
                && search("TERMINAL").chosenEntry?.name == "New terminal")

        // One project: all of its conversations and nothing else.
        precondition(
            headings(search("", in: api)) == ["Past conversations"]
                && names(search("", in: api), "Past conversations")!.count == 16)
        precondition(
            names(search("rate", in: api), "Past conversations") == ["Tune rate limits"]
                && headings(search("zzz", in: api)) == ["No results"])

        // An open conversation is a tab and no longer a past one.
        func conversation(_ title: String) -> SearchPalette.Target {
            search(title, in: api).chosenEntry!.target
        }
        let one = conversation("Open one")
        store.select(path: card.path)
        controller.open(one, newTab: false)
        let tab = store.selected!
        tab.chat.restored(Loaded(name: "Open one"))
        precondition(
            store.selectedPath == api.path && tab.saved.conversation == "Open one"
                && tab.agent == first && !tab.chat.started)
        precondition(
            headings(search("open one")) == ["Open tabs", "Actions"]
                && names(search("open one"), "Open tabs") == ["Open one"])
        // The project's own list keeps it in its place, and choosing it again selects its tab.
        precondition(names(search("", in: api), "Past conversations")!.count == 16)
        for _ in 1...3 { controller.open(conversation("Open one"), newTab: false) }
        precondition(store.sessions.count == 1 && store.selected === tab)

        // Return takes an unused tab, also that of another project. ⌘Return does not.
        controller.newSession()
        let unused = store.selected!
        controller.open(conversation("Old 1"), newTab: true)
        precondition(
            store.sessions.count == 3 && store.sessions.contains { $0 === unused }
                && store.selected!.saved.conversation == "Old 1")
        store.select(unused)
        store.select(path: card.path)
        controller.open(conversation("Old 2"), newTab: false)
        precondition(
            store.sessions.count == 3 && !store.sessions.contains { $0 === unused }
                && store.selected!.saved.conversation == "Old 2")

        // A tab with text stays as it is, and does not take the keyboard while it is passed.
        controller.newSession()
        let words = store.selected!
        words.setup!.prompt = "words"
        store.select(path: card.path)
        let token = words.setup!.promptFocusToken
        controller.open(conversation("Old 3"), newTab: false)
        precondition(
            store.selected!.saved.conversation == "Old 3" && words.setup!.prompt == "words"
                && words.setup!.promptFocusToken == token)

        // A project comes with its last tab, and a tab with its project.
        controller.open(.project(card), newTab: false)
        precondition(store.selectedPath == card.path && store.selected == nil)
        controller.open(.tab(tab), newTab: true)
        controller.open(.project(card), newTab: false)
        controller.open(.project(api), newTab: false)
        precondition(
            store.selected === tab && !names(search(""), "Actions")!.contains("Reopen closed tab"))
        store.close(tab)
        precondition(names(search("x"), "Actions") == SearchPalette.Action.allCases.map(\.rawValue))
        controller.open(.action(.reopenTab), newTab: false)
        precondition(
            store.selected!.saved.conversation == "Open one"
                && !store.sessions.contains(where: \.busy))

        let day = 86_400.0
        let now = Calendar.current.startOfDay(for: Date()).addingTimeInterval(day / 2)
        precondition(
            [0.1, 1, 3, 6, 7, 13].map {
                RelativeTime.longAge(now.addingTimeInterval(-$0 * day), now: now)
            }
                == ["2h", "Yesterday", "3 days ago", "6 days ago", "last week", "last week"])
        precondition(
            RelativeTime.longAge(now.addingTimeInterval(-14 * day), now: now)
                == RelativeTime.age(now.addingTimeInterval(-14 * day), now: now))
    }

    /// Logos and colours, changing the account of a new tab, and the Copilot
    /// preview, under which nothing may start.
    @MainActor
    private static func checkProviders() {
        func rgb(_ color: Color) -> [Double] {
            let color = NSColor(color).usingColorSpace(.sRGB)!
            return [color.redComponent, color.greenComponent, color.blueComponent].map(Double.init)
        }
        func hex(_ color: Color) -> String {
            "#" + rgb(color).map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
        }
        func shows(_ agent: AgentID, _ mark: BrandMark, _ colour: String) -> Bool {
            agent.mark == mark && hex(agent.accent) == colour
        }

        let accounts = AccountRegistry.accounts
        let remembered = AccountRegistry.remembered
        let chosen = AccountColours.shared.chosen
        defer {
            (AccountRegistry.accounts, AccountRegistry.remembered, AccountColours.shared.chosen) = (
                accounts, remembered, chosen
            )
        }
        AccountColours.shared.chosen = [:]
        let copilot = AgentID.copilotPreview

        // The set, and the installer's accounts before any choice.
        precondition(
            AccountColour.allCases.map { "\($0.name) \(hex($0.color))" } == [
                "Orange #E88952", "Yellow #E0B83F", "Green #10A37F",
                "Blue #38BDF8", "Purple #9B7BFF", "Pink #F07AB8", "Silver #C3C9D4",
            ])
        precondition(
            AccountRegistry.builtIn.map(\.label) == ["Claude Personal", "Claude Work", "Codex"])
        AccountRegistry.accounts =
            AccountRegistry.builtIn + [AccountConfig(id: "codex-work", provider: .codex)]
        let installed = AgentID.allCases
        precondition(
            (installed + [copilot]).map(\.colour) == [.orange, .blue, .green, .yellow, .purple])
        precondition(installed.map(\.mark) == [.claude, .claude, .codex, .codex])

        // A choice counts for one account, also when another one has that colour.
        var saves: [String] = []
        let colours = AccountColours(saved: nil) { saves.append("\($1.rawValue) \($0.rawValue)") }
        colours.choose(.orange, for: installed[1])
        precondition(
            installed.map(colours.colour) == [.orange, .orange, .green, .yellow]
                && saves == ["claude-work orange"])

        // Saved colours, also edited by hand: a bad one never costs the others or the rest of the file.
        func opened(_ value: String) -> [AccountColour] {
            let file = Data(
                #"{"version":1,"recents":[],"favorites":["/a"],"agentPreferences":{},"projectPreferences":{},"accountColours":\#(value)}"#
                    .utf8)
            let data = try! JSONDecoder().decode(PreferencesData.self, from: file)
            let again = try! JSONDecoder().decode(
                PreferencesData.self, from: JSONEncoder().encode(data))
            precondition(
                data.favorites == ["/a"]
                    && again.accountColours?.names == data.accountColours?.names)
            return installed.map(AccountColours(saved: again.accountColours).colour)
        }
        precondition(
            opened(#"{"claude-work":"pink","codex":"silver"}"#) == [
                .orange, .pink, .silver, .yellow,
            ])
        precondition(
            opened(
                ##"{"claude-work":"teal","claude-personal":"#FF0000","codex":7,"codex-work":"pink"}"##
            ) == [.orange, .blue, .green, .pink])
        precondition(
            ["null", "[]", "\"pink\"", "{}"].allSatisfy {
                opened($0) == [.orange, .blue, .green, .yellow]
            })

        // As read from an accounts file, with names and toolbar colours of its own.
        let file = try! JSONDecoder().decode(
            [AccountConfig].self,
            from: Data(
                """
                [{"id":"one","provider":"claude","label":"Claude 5X","accent":"#CBA6F7"},{"id":"two","provider":"claude","accent":"#000000"},
                 {"id":"three","provider":"codex","accent":"#E5E7EB"},{"id":"one","provider":"codex"},
                 {"id":"four","provider":"copilot"},{"id":"copilot-preview","provider":"claude"}]
                """.utf8))
        AccountRegistry.accounts = AccountRegistry.usable(file)
        let one = AgentID(rawValue: "one")
        let two = AgentID(rawValue: "two")
        let three = AgentID(rawValue: "three")
        precondition(AgentID.allCases == [one, two, three] && one.label == "Claude 5X")
        precondition(
            shows(one, .claude, "#E88952") && shows(two, .claude, "#38BDF8")
                && shows(three, .codex, "#10A37F"))
        precondition(
            shows(copilot, .copilot, "#9B7BFF") && !copilot.isConfigured
                && AgentID(argument: "copilot") == nil)
        for mark in [BrandMark.claude, .codex, .copilot] {
            precondition(mark.image.isValid && mark.image.size.width > 0)
        }

        // Other ids never take the colour of an installer's account, and the first seven differ.
        let many = ["x", "claude-work", "y", "z", "codex", "a", "b", "c", "d"].map {
            AccountConfig(id: $0, provider: .claude)
        }
        let start = AccountColour.starting(for: many)
        precondition(
            start["claude-work"] == .blue && start["codex"] == .green && start["x"] == .orange
                && start["b"] == .purple)
        precondition(Set(many.prefix(7).map { start[$0.id]! }).count == 7 && start.count == 9)

        // A removed account keeps the look of its provider, or its chosen colour.
        AccountRegistry.remembered = [
            AccountConfig(id: "gone", provider: .codex, label: "Old", accent: "#FF0000")
        ]
        let gone = AgentID(rawValue: "gone")
        precondition(
            shows(gone, .codex, "#10B981")
                && gone.missingText == "Account not configured: Old (gone)")

        AccountRegistry.remembered = AccountRegistry.builtIn
        precondition(shows(AgentID(rawValue: "claude-work"), .claude, "#38BDF8"))
        AccountRegistry.remembered = [AccountConfig(id: "gone", provider: .codex, label: "Old")]
        AccountColours.shared.chosen = ["gone": .pink]
        precondition(shows(gone, .codex, "#F07AB8"))
        AccountColours.shared.chosen = [:]

        // Send arrow on each colour, and effort text on its tint: 4.5 to 1.
        func contrast(_ a: [Double], _ b: [Double]) -> Double {
            func light(_ rgb: [Double]) -> Double {
                zip(
                    rgb.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) },
                    [0.2126, 0.7152, 0.0722]
                ).map(*).reduce(0, +)
            }
            let (x, y) = (light(a), light(b))
            return (max(x, y) + 0.05) / (min(x, y) + 0.05)
        }
        precondition(abs(contrast([0, 0, 0], [1, 1, 1]) - 21) < 0.01)
        for colour in AccountColour.allCases {
            let accent = rgb(colour.color)
            func onBox(_ tint: Double) -> [Double] {
                zip(accent, rgb(Theme.Palette.composerBackground)).map {
                    $0 * tint + $1 * (1 - tint)
                }
            }
            precondition(
                contrast(rgb(one.onAccent), accent) >= 4.5
                    && contrast(accent, onBox(Theme.Tint.effort)) >= 4.5)
            precondition(
                contrast(rgb(Theme.Palette.textPrimary), onBox(Theme.Tint.effortActive)) >= 4.5)
        }

        // Another account changes that tab only, keeps its text and starts nothing.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let store = SessionStore(folder: folder)
        store.open(project)
        let controller = WorkspaceController(store: store)
        let tabs = [one, three, one].map { agent in
            let saved = SavedTab(
                id: UUID(), project: project.path, agent: agent, model: "m", effort: "high")
            return controller.session(for: saved, in: project, text: "text of \(agent.rawValue)")
        }
        tabs.forEach(store.add)
        let setup = tabs[2].setup!
        for agent in [three, two, copilot, one, three] { setup.selectAgent(agent) }
        precondition(
            tabs.map(\.agent) == [one, three, three]
                && tabs.map { $0.setup!.prompt } == ["text of one", "text of three", "text of one"])
        precondition(
            tabs[0].saved.model == "m" && tabs[1].saved.model == "m"
                && !tabs.contains { $0.locked || $0.busy })

        // The preview keeps its look with a model that Codex has too, and cannot send.
        setup.selectAgent(copilot)
        precondition(setup.modelChipLabel == "Auto" && setup.effortChipLabel == "High")
        setup.selectModel("gpt-5")
        precondition(shows(tabs[2].agent, .copilot, "#9B7BFF"))
        setup.start()
        precondition(
            setup.blockingIssue == "Copilot is not connected yet" && !setup.canStart
                && !setup.isLaunching)
        do {
            try setup.onLaunch!(
                LaunchRequest(
                    agent: copilot, project: project, model: nil, effort: nil, prompt: "x"))
            preconditionFailure("started the Copilot preview")
        } catch { precondition(error.localizedDescription == "Copilot is not connected yet") }
        precondition(!tabs[2].locked && setup.prompt == "text of one")
        precondition(setup.agentChoices == [one, two, three, copilot])
        setup.selectModel(nil)

        // It comes back with its text. Older versions could not read a Copilot account in the file.
        store.save()
        let (saved, drafts, _) = SessionStore(folder: folder).load()
        precondition(
            saved.accounts?.map(\.id) == ["one", "three"] && saved.tabs![2].agent == copilot)
        let back = controller.session(for: saved.tabs![2], in: project, text: drafts[2].text)
        precondition(
            back.agent == copilot && back.setup!.prompt == "text of one" && back.usable
                && !back.setup!.canStart)
        precondition(back.setup!.modelChipLabel == "Auto" && back.setup!.effortChipLabel == "High")
        back.setup!.selectAgent(one)
        precondition(
            back.setup!.blockingIssue == nil && !back.setup!.needsMessage
                && back.setup!.prompt == "text of one")
        back.setup!.prompt = " \n"
        precondition(back.setup!.needsMessage)
    }

    /// With real processes, in a temporary folder.
    private static func checkLeftovers() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        func files() -> [String] {
            (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.sorted() ?? []
        }
        /// A shell with a child in its own process group, as the agents run commands.
        func start(tab: UUID) -> (process: Process, record: AgentRecord, child: AgentRecord) {
            let process = Process()
            let output = Pipe()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            process.arguments = ["-c", "set -m; sleep 60 >/dev/null & echo $!; wait"]
            process.standardOutput = output
            try! process.run()
            let child = pid_t(
                String(decoding: output.fileHandleForReading.availableData, as: UTF8.self)
                    .trimmingCharacters(in: .whitespacesAndNewlines))!
            return (
                process, AgentRecords.record(of: process.processIdentifier, tab: tab)!,
                AgentRecords.record(of: child, tab: tab)!
            )
        }
        func runs(_ record: AgentRecord) -> Bool {
            !AgentRecords.isGone(record.pid, record.started)
        }

        precondition(AgentRecords.endLeftovers(in: folder).isEmpty)
        let tab = UUID()
        let agent = start(tab: tab)
        precondition(getpgid(agent.child.pid) != getpgid(agent.record.pid))

        // Its AgentPier, this process, still runs.
        AgentRecords.save(agent.record, in: folder)
        precondition(
            AgentRecords.endLeftovers(in: folder).isEmpty && runs(agent.record)
                && files().count == 1)

        // Another process has the number now.
        var orphan = agent.record
        orphan.ownerStarted -= 1
        var reused = orphan
        reused.started -= 1
        AgentRecords.save(reused, in: folder)
        precondition(
            AgentRecords.endLeftovers(in: folder).isEmpty && runs(agent.record) && files().isEmpty)

        // It does not end: the tab is reported and the records stay.
        AgentRecords.save(orphan, in: folder)
        var sent: [Int32] = []
        let stuck = AgentRecords.endLeftovers(in: folder, grace: 0.1, force: 0.1) {
            sent.append($1)
        }
        precondition(stuck == [tab] && sent == [SIGTERM, SIGTERM, SIGKILL, SIGKILL])
        precondition(files() == [agent.record.pid, agent.child.pid].map { "\($0).json" }.sorted())

        // It ends, with its child. The owner's number now belongs to another user.
        orphan.owner = 1
        AgentRecords.save(orphan, in: folder)
        precondition(AgentRecords.endLeftovers(in: folder).isEmpty)
        precondition(!runs(agent.record) && !runs(agent.child) && files().isEmpty)
    }

    /// The arrow keys in a chat's empty message box, without and with its view.
    @MainActor
    private static func checkRecall() {
        let folder = FileManager.default.temporaryDirectory
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let agent = AgentID.fallback
        func tab(_ items: [ChatItem], in project: Project) -> (Session, Fake) {
            let fake = Fake()
            let chat = DeferredChat(restoring: "c1", agent: agent, project: project) { _ in fake }
            chat.restored(Loaded(items: items))
            return (
                Session(
                    id: UUID(), agent: agent, project: project, preference: LaunchPreference(),
                    chat: chat), fake
            )
        }
        func user(_ text: String) -> ChatItem { ChatItem(kind: .user, text: text) }
        let long = "Fix this:\n\n```\n\tlet a = \"👩🏻‍💻\"\n```\n– done"
        let items = [
            user("same"), ChatItem(kind: .assistant, text: "no"), user("same"),
            ChatItem(kind: .tool, text: "", toolName: "Bash"),
            ChatItem(kind: .user, text: "No answer", isAnswer: true), user(long),
            ChatItem(kind: .notice, text: "no"),
        ]

        var (session, fake) = tab(items, in: project)
        precondition(session.recall(earlier: false) == .stay && session.chatDraft.isEmpty)
        // To the oldest and back; the same text twice counts twice.
        precondition(
            (0..<4).map { _ in session.recall(earlier: true) } == [
                .show(long), .show("same"), .show("same"), .stay,
            ])
        precondition(session.recalled == items[0].id)
        precondition(
            (0..<4).map { _ in session.recall(earlier: false) } == [
                .show("same"), .show(long), .show(""), .stay,
            ])
        precondition(session.recalled == nil && session.recall(earlier: true) == .show(long))
        // A message from the running agent comes after those from before.
        precondition(session.chat.send("go"))
        fake.items = [user("go")]
        precondition(session.recall(earlier: false) == .show("go"))
        // The agent did not take it, so it is the user's text again.
        fake.items = []
        precondition(session.recall(earlier: true) == .moveCursor && session.chatDraft == "go")
        // Changed, also back to what it was, and only spaces.
        session.chatDraft = ""
        precondition(session.recall(earlier: true) == .show(long))
        session.chatDraft += "x"
        session.chatDraft = long
        for text in [long, " "] {
            session.chatDraft = text
            precondition(
                [true, false].allSatisfy { session.recall(earlier: $0) == .moveCursor }
                    && session.chatDraft == text)
        }
        // A suggestion does not come back.
        session.chatDraft = ""
        session.suggestion = "idea"
        precondition(
            session.recall(earlier: true) == .show(long)
                && session.recall(earlier: false) == .show("") && session.suggestion == nil)

        // A recalled message that comes back is not doubled; other text stays.
        (session, fake) = tab([user("old")], in: project)
        precondition(session.chat.send("one"))
        fake.items = [user("one"), user("two")]
        precondition(session.recall(earlier: true) == .show("two"))
        fake.onReturned?(["one", "two"], true)
        precondition(session.chatDraft == "one\n\ntwo" && session.recalled == nil)
        session.chatDraft = ""
        precondition(session.recall(earlier: true) == .show("two"))
        fake.onResumeFailed?(ResumeFailure(reason: "gone", unsent: "one\n\ntwo"))
        precondition(session.chatDraft == "one\n\ntwo")
        fake.items = []
        session.chatDraft = ""
        precondition(session.recall(earlier: true) == .show("old"))
        fake.onReturned?(["older"], true)
        precondition(session.chatDraft == "older\n\nold")
        // A skipped question of Codex is no message, also after a restart.
        let skipped = parseCodex([
            "turns": [
                [
                    "items": ["go", "No answer"].map {
                        ["type": "userMessage", "content": [["type": "text", "text": $0]]]
                    }
                ]
            ]
        ])
        precondition(skipped.items.map(\.isAnswer) == [false, true])

        // A refused message was not sent.
        (session, fake) = tab(
            [user("old")], in: Project(path: "/nonexistent/a", lastOpened: nil, isFavorite: false))
        precondition(!session.chat.send("refused") && session.recall(earlier: true) == .show("old"))
        (session, fake) = tab([], in: project)
        precondition(session.recall(earlier: true) == .stay)

        // The view, with keys as the window gets them.
        (session, fake) = tab([user("/cost"), user("one"), user("a\nb\nc")], in: project)
        struct Host: View {
            let session: Session
            var body: some View {
                ChatView(
                    chat: session.chat, agent: session.agent, directory: "/nonexistent",
                    draft: Bindable(session).chatDraft,
                    attachments: Bindable(session).chatAttachments,
                    suggestion: Bindable(session).suggestion, recalled: session.recalled != nil,
                    onArrow: session.recall,
                    onAttach: session.attach, onNewChat: {})
            }
        }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 500), styleMask: .titled,
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: Host(session: session))
        func settle() { RunLoop.main.run(until: .now + 0.03) }
        var field: PromptTextView { window.firstResponder as! PromptTextView }
        for _ in 0..<100 where !(window.firstResponder is PromptTextView) { settle() }
        func press(_ code: UInt16, _ text: String, _ flags: NSEvent.ModifierFlags = []) {
            window.sendEvent(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                    windowNumber: window.windowNumber,
                    context: nil, characters: text, charactersIgnoringModifiers: text,
                    isARepeat: false, keyCode: code)!)
            settle()
            precondition(field.string == session.chatDraft || field.hasMarkedText())
        }
        func up(_ flags: NSEvent.ModifierFlags = []) {
            press(126, "\u{F700}", flags.union([.function, .numericPad]))
        }
        func down() { press(125, "\u{F701}", [.function, .numericPad]) }
        func left() { press(123, "\u{F702}", [.function, .numericPad]) }
        var cursor: NSRange { field.selectedRange() }

        up()
        precondition(
            session.chatDraft == "a\nb\nc" && cursor == NSRange(location: 5, length: 0)
                && !session.chat.started)
        left()  // The cursor alone changes nothing.
        up()
        precondition(session.chatDraft == "one")
        // One Undo goes back to before the recall, and Redo returns.
        field.undoManager!.undo()
        precondition(session.chatDraft.isEmpty && field.string.isEmpty && session.recalled == nil)
        field.undoManager!.redo()
        precondition(session.chatDraft == "one" && field.string == "one")
        field.undoManager!.undo()
        for _ in 0..<3 { up() }
        precondition(session.chatDraft == "/cost")
        for _ in 0..<3 { down() }
        precondition(session.chatDraft.isEmpty)
        // Own text: only the cursor moves. Undo takes the typing back first.
        up()
        press(7, "x")
        precondition(session.chatDraft == "a\nb\ncx" && session.recalled == nil)
        up()
        precondition(session.chatDraft == "a\nb\ncx" && cursor.location == 3)
        field.undoManager!.undo()
        precondition(session.chatDraft == "a\nb\nc")
        field.undoManager!.undo()
        precondition(session.chatDraft.isEmpty)
        // With Shift, Option and Command the text view's own commands run.
        up()
        up(.shift)
        precondition(session.chatDraft == "a\nb\nc" && cursor.length > 0)
        up(.command)
        precondition(session.chatDraft == "a\nb\nc" && cursor == NSRange(location: 0, length: 0))
        // Return sends; Option-Return is a new line; Tab takes a suggestion.
        press(36, "\r")
        precondition(
            session.chatDraft.isEmpty && session.chat.started && !field.undoManager!.canUndo)
        session.suggestion = "idea"
        settle()
        press(48, "\t")
        precondition(
            session.chatDraft == "idea" && session.suggestion == nil && cursor.location == 4)
        press(36, "\r", .option)
        precondition(session.chatDraft == "idea\n")
        // More lines than fit: the last one, with the cursor, is in view.
        session.chatDraft = (0..<40).map(String.init).joined(separator: "\n")
        for _ in 0..<5 { settle() }
        precondition(
            field.visibleRect.minY > 0 && abs(field.visibleRect.maxY - field.frame.maxY) < 2)
        // A narrower window breaks the lines anew, and the box grows with them.
        let tall = field.enclosingScrollView!.frame.height
        session.chatDraft = String(repeating: "word ", count: 30)
        for _ in 0..<100 where field.enclosingScrollView!.frame.height == tall { settle() }
        let before = field.enclosingScrollView!.frame.height
        window.setContentSize(NSSize(width: 300, height: 500))
        for _ in 0..<5 { settle() }
        precondition(field.enclosingScrollView!.frame.height > before)
        // An unfinished accent removes a suggestion, and the arrows leave it alone.
        session.chatDraft = ""
        session.suggestion = "idea"
        settle()
        field.setMarkedText(
            "´", selectedRange: NSRange(location: 1, length: 0),
            replacementRange: NSRange(location: NSNotFound, length: 0))
        settle()
        precondition(session.suggestion == nil && field.hasMarkedText())
        session.suggestion = "late"
        settle()
        up()
        precondition(session.suggestion == nil && session.recalled == nil)

        // The prompt field of the launcher and of a new chat: the arrows only
        // move the cursor, and Return is a new line.
        final class Text { var value = "" }
        let text = Text()
        window.contentView = NSHostingView(
            rootView: PromptEditor(
                text: Binding {
                    text.value
                } set: {
                    text.value = $0
                }, height: .constant(80), isFocused: .constant(true), scale: 1, accent: .white,
                focusToken: 0, onSubmit: { preconditionFailure("started") }, onCancel: {}))
        window.makeFirstResponder(nil)
        for _ in 0..<100 where !(window.firstResponder is PromptTextView) { settle() }
        session.chatDraft = ""
        up()
        for (code, key) in [(7, "x"), (36, "\r"), (7, "x")] as [(UInt16, String)] {
            session.chatDraft += key == "\r" ? "\n" : key
            press(code, key)
        }
        up()
        precondition(text.value == "x\nx" && cursor.location == 1)
        down()
        precondition(text.value == "x\nx" && cursor.location == 3)
        window.close()
    }

    /// A first message is unsent text until the agent answers.
    @MainActor
    private static func checkFirstMessage(in project: Project) {
        let fake = Fake()
        let chat = DeferredChat(project: project) { _ in fake }
        try! chat.start("first")
        let tab = Session(
            id: UUID(), setup: ComposerModel(agent: nil, project: project), project: project,
            chat: chat)
        tab.chatDraft = "next"
        fake.sessionID = "c2"
        precondition(tab.unsent == "first\n\nnext" && tab.saved.conversation == nil)
        fake.answered = true
        precondition(tab.unsent == "next" && tab.saved.conversation == "c2")
    }

    private static func checkZoom() {
        // Up to the limit, down to the other one and back, 10 points at a time.
        var saved: [Int] = []
        let zoom = Zoom(saved: nil) { saved.append($0) }
        precondition(zoom.percent == 100 && zoom.scale == 1)
        for _ in 0..<12 { zoom.zoomIn() }
        precondition(zoom.percent == 200 && !zoom.canZoomIn && zoom.canZoomOut)
        for _ in 0..<15 { zoom.zoomOut() }
        precondition(zoom.percent == 70 && zoom.canZoomIn && !zoom.canZoomOut)
        for _ in 0..<3 { zoom.zoomIn() }
        precondition(zoom.percent == 100 && zoom.scale == 1)
        zoom.reset()  // Already there, so nothing is saved.
        precondition(
            saved == [
                110, 120, 130, 140, 150, 160, 170, 180, 190, 200,
                190, 180, 170, 160, 150, 140, 130, 120, 110, 100, 90, 80, 70, 80, 90, 100,
            ])
        zoom.zoomOut()
        zoom.reset()
        precondition(zoom.percent == 100 && saved.suffix(2) == [90, 100])

        // A saved value that was edited by hand never costs the rest of the file.
        func opened(_ value: String?) -> Int {
            let field = value.map { ",\"zoom\":\($0)" } ?? ""
            let file = Data(
                #"{"version":1,"recents":[],"favorites":["/a"],"agentPreferences":{},"projectPreferences":{}\#(field)}"#
                    .utf8)
            let data = try! JSONDecoder().decode(PreferencesData.self, from: file)
            precondition(data.favorites == ["/a"])
            // Written and read again, it stays the same.
            let again = try! JSONDecoder().decode(
                PreferencesData.self, from: JSONEncoder().encode(data))
            precondition(again.favorites == ["/a"] && again.zoom?.percent == data.zoom?.percent)
            return Zoom(saved: data.zoom?.percent).percent
        }
        precondition(
            [nil, "null", "\"large\"", "[130]", "true"].map(opened) == [100, 100, 100, 100, 100])
        precondition(
            ["0", "-50", "9999", "113", "130", "116.5"].map(opened) == [70, 70, 200, 110, 130, 120])

        // The keys, also with the number pad and caps lock.
        precondition(
            Zoom.command(for: "+", [.command, .shift]) == .zoomIn
                && Zoom.command(for: "=", .command) == .zoomIn)
        precondition(
            Zoom.command(for: "+", [.command, .numericPad]) == .zoomIn
                && Zoom.command(for: "-", [.command, .capsLock]) == .zoomOut)
        precondition(Zoom.command(for: "0", .command) == .reset)
        precondition(
            Zoom.command(for: "+", .shift) == nil
                && Zoom.command(for: "-", [.command, .option]) == nil)
        precondition(
            Zoom.command(for: "=", [.command, .shift]) == nil
                && Zoom.command(for: "1", .command) == nil)
    }

    private static func checkDaysLog() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("new/days.txt")
        func day(_ day: Int, hour: Int) -> Date {
            Calendar(identifier: .gregorian).date(
                from: DateComponents(year: 2026, month: 1, day: day, hour: hour))!
        }
        for date in [day(2, hour: 0), day(2, hour: 23), day(3, hour: 0)] {
            DaysLog.record(date, in: file)
        }
        precondition((try? String(contentsOf: file, encoding: .utf8)) == "2026-01-02\n2026-01-03\n")
        DaysLog.record(in: folder)  // A folder cannot be written as a file; must not crash.
    }
}
