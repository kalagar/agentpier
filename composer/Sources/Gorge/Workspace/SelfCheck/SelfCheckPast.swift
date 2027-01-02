import AppKit
import SwiftUI
import os

extension SessionHistory {
    /// Which past conversations are listed, with made-up files and a stub of Codex.
    @MainActor
    static func checkPast() {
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
            try! PastReader.claude(agent, home: home, folders: [project.path], archived: archived)
        }
        precondition(list(a).isEmpty)  // Never used.
        // A chat of a worktree, or one that moved there, is listed with where it last worked.
        let tree = directory("trees/t")
        _ = directory("trees/t/sub")
        let moved = write([user("moved", a), answer(a), answer(tree.appendingPathComponent("sub"), at: "2026-07-03T10:00:00.000Z")])
        let both = try! PastReader.claude(agent, home: home, folders: [a.path, tree.path], archived: [])
        precondition(both.map(\.id) == [moved] && both[0].folder == PastReader.canonical(tree.path))
        precondition(list(a).map(\.folder) == [nil])
        try! manager.removeItem(at: directory("claude/projects/x").appendingPathComponent("\(moved).jsonl"))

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
            AgentID(rawValue: "b"), home: linked, folders: [slash.path], archived: [])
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
            fails { _ = try PastReader.claude(agent, home: home, folders: [a.path], archived: []) }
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
            try PastReader.codex(codex, path: stub.path, folders: [dash.path], timeout: timeout, first)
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
                _ = try PastReader.codex(codex, path: "/nonexistent/codex", folders: [dash.path]) {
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
    static func checkPastLists() {
        AccountRegistry.accounts = [
            AccountConfig(id: "a", provider: .claude, label: "First"),
            AccountConfig(id: "c", provider: .codex, label: "Second"),
        ]
        final class Source: @unchecked Sendable {
            let lock = NSLock()
            var calls: [String] = [], times = ["one": 1.0, "two": 2], broken = true, held = true
        }
        let source = Source()
        let past = PastConversations { agent, folders, first in
            let (times, broken) = source.lock.withLock {
                source.calls.append("\(agent.rawValue) \(folders.joined(separator: ","))")
                return (source.times, source.broken)
            }
            if agent == .copilot {
                while source.lock.withLock({ source.held }) { try await Task.sleep(for: .milliseconds(5)) }
                return []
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
        wait { calls() == 3 }
        for _ in 0..<10 { past.refresh(a) }
        wait { !past.failures(in: a).isEmpty && ids(a).count == 3 && calls() == 5 }
        precondition(
            ids(a) == ["index", "two", "one"] && ids(a, except: ["a two"]) == ["index", "one"]
                && ids(b).isEmpty)
        precondition(
            past.failures(in: a) == [
                "Can't read the conversations of Second. Codex app-server did not respond in time."
            ])
        // All that shows while Copilot has not answered. Then it is asked once more.
        precondition(!past.isIdle)
        source.lock.withLock { source.held = false }
        wait { past.isIdle }
        precondition(calls() == 6)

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
        precondition(source.calls.sorted() == ["c /x/a", "copilot-preview /x/a"])

        // Copilot lists every folder at once, so its projects are asked together.
        source.lock.withLock { (source.calls, source.held) = ([], true) }
        past.refresh(all: [a, b])
        wait { source.lock.withLock { source.calls.filter { $0.hasPrefix("copilot") }.count == 2 } }
        precondition(past.isReading([a]) == false) // Both were read before.
        source.lock.withLock { source.held = false }
        wait { past.isIdle }
    }

    /// Opening past conversations. Nothing is sent, and no main queue runs here.
    @MainActor
    static func checkPastTabs() {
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

        // Copilot tells model and effort when the conversation loads.
        let copilot = PastConversation(id: "g1", agent: .copilot, title: "t", last: Date())
        controller.open(copilot, in: project)
        let reopened = store.selected!
        precondition(reopened.agent == .copilot && reopened.saved.model == nil && !reopened.chat.started)
        precondition(store.openConversations.contains(copilot.key))
        reopened.chat.restored(SessionHistory.Loaded(name: "Given name", choice: LaunchPreference(model: "deep", effort: "high")))
        precondition(reopened.title == "Given name" && reopened.modelAndEffort == ["deep", "High"], "\(reopened.modelAndEffort)")
        precondition(reopened.saved.model == "deep" && reopened.saved.effort == "high")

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

}
