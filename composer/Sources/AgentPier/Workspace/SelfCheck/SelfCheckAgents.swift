import AppKit
import SwiftUI
import os

extension SessionHistory {

    /// The MCP list against a stub, and what it makes of each provider's answers.
    @MainActor
    private static func checkMcp(_ folder: URL, stub: (String, String) -> Void, wait: (() -> Bool) -> Void) {
        stub("claude", #"""
            while read -r line; do
              id=$(printf '%s' "$line" | sed 's/.*"request_id":"\([^"]*\)".*/\1/')
              reply() { printf '{"type":"control_response","response":{"request_id":"%s",%s}}\n' "$id" "$1"; }
              case "$line" in
                *'"initialize"'*) reply '"subtype":"success","response":{}' ;;
                *mcp_status*) reply '"subtype":"success","response":{"mcpServers":[{"name":"a","status":"connected","tools":[1]},{"name":"b","status":"failed","error":"no such command"}]}' ;;
                *) sleep 0.3; reply '"subtype":"error","error":"refused"' ;;
              esac
            done
            """#)
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let session = Session(
            id: UUID(), agent: AgentID(rawValue: "claude-personal"), project: project,
            preference: LaunchPreference(model: nil, effort: nil),
            chat: DeferredChat(project: project) { _ in throw ProcessError.failed("No chat here.") })
        let list = session.mcp
        func run(_ body: @escaping @MainActor () async -> Void) {
            var done = false
            Task { await body(); done = true }
            wait { done }
        }
        run { await list.load() }
        precondition(list.servers == [McpServer(name: "a", state: .connected(tools: 1)),
                                      McpServer(name: "b", state: .failed("no such command"))])
        var changed = false
        Task { await list.set(list.servers![0], on: false, among: [session]); changed = true }
        wait { list.switching["a"] == false }
        wait { changed }
        precondition(list.switching.isEmpty && list.errors["a"] == "refused")
        run { await list.reconnect("b") }
        precondition(list.errors["b"] == "refused" && list.reconnecting.isEmpty)

        let timeout = McpList.timeout
        McpList.timeout = .seconds(1)
        defer { McpList.timeout = timeout }
        stub("claude", "exec sleep 5")
        run { await list.load() }
        precondition(list.unreadable)

        let codex = McpList.codexServers(
            [["name": "own", "runtimeStatus": "notStarted"],
             ["name": "shared", "runtimeStatus": "connected", "tools": ["t": 1]],
             ["name": "plugged", "pluginId": "demo@m"]],
            config: ["layers": [["name": ["type": "project"], "config": ["mcp_servers": ["shared": [:]]]]]])
        precondition(codex.map(\.state) == [.on, .connected(tools: 1), .off])
        precondition(codex.map { $0.locked != nil } == [false, true, false] && codex[2].plugin == "demo@m")
        precondition(McpList.keyPath(["plugins", "demo@m", "mcp_servers", "a-b", "enabled"])
            == #"plugins."demo@m".mcp_servers.a-b.enabled"#)
        precondition(SuggestionCatalog.matches("/m", in: [SuggestionCatalog.mcpCommand]).count == 1
            && SuggestionCatalog.matches("$m", in: [SuggestionCatalog.mcpCommand]).isEmpty)
        // Claude's commands are for a `/` word that is the whole message.
        precondition(["say /m", "/m now", "a\n/m"].allSatisfy { SuggestionCatalog.matches($0, in: [SuggestionCatalog.mcpCommand]).isEmpty })
    }

    /// Records and failed resumes with real processes, but stubs for the agents.
    @MainActor
    static func checkAgentProcesses() {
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

        checkMcp(folder, stub: stub, wait: wait)

        /// Starts a chat on a stub, sends two messages and waits for the end.
        func claude(_ script: String) -> (failure: ResumeFailure?, items: [ChatItem]) {
            stub("claude", script)
            let chat = try! ClaudeChat(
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

        // Only an agent that never answered failed to start.
        precondition(offline.items.last?.failedStart == true && offline.items.last?.notSent == false)
        let ran = claude(
            #"echo '{"type":"assistant","message":{"content":[{"type":"text","text":"hi"}]}}'; exit 1"#
        )
        precondition(ran.items.last?.kind == .notice && ran.items.last?.failedStart == false)
        let opened = claude(#"echo '{"type":"system","subtype":"init","session_id":"c1"}'; exit 1"#)
        precondition(opened.items.last?.failedStart == false)

        checkToolTurns(in: folder, stub: stub, wait: wait)
        wait { recorded().isEmpty }
        checkSuggestions(in: folder, stub: { stub("claude", $0) }, wait: wait)
        checkClaudeImages(in: folder, stub: { stub("claude", $0) }, wait: wait)
        checkPermissions(in: folder, stub: { stub("claude", $0) }, wait: wait)
        checkOpenChat(in: folder, stub: { script in
            stub("claude", script)
            stub("codex", script)
        }, wait: wait)
        stub("copilot", "exit 1")  // The accounts in Settings ask it too.
        stub("agy", "exit 1")
        checkSignOut(in: folder, stub: { stub("claude", $0) }, wait: wait)
        checkSideChats(in: folder, stub: stub, wait: wait, running: { !recorded().isEmpty })
        checkCodex(
            in: folder, stub: { stub("codex", $0) }, wait: wait, running: { !recorded().isEmpty })
        checkCopilot(in: folder, stub: { stub("copilot", $0) }, wait: wait)
        wait { recorded().isEmpty }
        checkGemini(in: folder, stub: { stub("agy", $0) }, wait: wait)
        wait { recorded().isEmpty }
        checkSkills(
            in: folder, stub: { stub("codex", $0) }, wait: wait, running: { !recorded().isEmpty })
        checkSlashCommands(in: folder, stub: { stub("claude", $0) }, wait: wait)
    }

    /// Claude's suggested next message, from the process to the chat field.
    @MainActor
    static func checkSuggestions(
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
                try ClaudeChat(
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

}

extension SessionHistory {

    /// An account added in Settings: the other entries keep their fields, its id
    /// and folder are its own, and a damaged file is not written.
    static func checkAddedAccount() {
        let none: (String) -> Bool = { _ in false }
        let saved = AccountRegistry.accounts
        defer { AccountRegistry.accounts = saved }
        AccountRegistry.accounts = AccountRegistry.builtIn
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("accounts.json")
        func entries() -> [[String: Any]] {
            let object = try! JSONSerialization.jsonObject(with: Data(contentsOf: file)) as! [String: Any]
            return object["accounts"] as! [[String: Any]]
        }
        // No file yet: the built-in accounts stay.
        let first = try! AccountRegistry.add(.codex, name: "Codex Work", descriptor: "", to: file, exists: none)
        precondition(first.rawValue == "codex-work" && first.config.home == "~/.codex-work")
        precondition(entries().map { $0["id"] as! String } == ["claude-personal", "claude-work", "codex", "codex-work"])
        precondition(AgentID.allCases.last == first)
        // Taken names, the CLI's own folder and a name without Latin letters.
        precondition(AccountRegistry.proposal(.claude, name: "Work", exists: none) == ("claude-work-2", "~/.claude-work-2"))
        precondition(AccountRegistry.proposal(.claude, name: "Claude", exists: none).id == "claude-2")
        precondition(AccountRegistry.proposal(.codex, name: "کار", exists: none).home == "~/.codex-2")
        precondition(AccountRegistry.proposal(.claude, name: "../Acme x", exists: none).home == "~/.claude-acme-x")
        precondition(AccountRegistry.proposal(.codex, name: "Old", exists: { $0 == "~/.codex-old" }).id == "codex-old-2")
        precondition(entries()[2]["iconStroke"] as? String == "#3d3f53")
        // An entry that the next launch cannot read stops the add.
        try! Data(#"{"accounts":[{"id":"a"}]}"#.utf8).write(to: file)
        precondition((try? AccountRegistry.add(.claude, name: "Acme", descriptor: "", to: file, exists: none)) == nil)
        // Fields that only the installer knows are kept.
        try! Data(#"{"accounts":[{"id":"a","provider":"claude","badge":"B"}]}"#.utf8).write(to: file)
        _ = try! AccountRegistry.add(.claude, name: "Acme", descriptor: "Client", to: file, exists: none)
        precondition(entries().count == 2 && entries()[0]["badge"] as? String == "B")
        precondition(entries()[1]["descriptor"] as? String == "Client")
        try! Data("not json".utf8).write(to: file)
        precondition((try? AccountRegistry.add(.claude, name: "Other", descriptor: "", to: file, exists: none)) == nil)
        precondition(try! Data(contentsOf: file) == Data("not json".utf8))
    }
}
