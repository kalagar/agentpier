import AppKit
import SwiftUI
import os

extension SessionHistory {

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
        checkSkills(
            in: folder, stub: { stub("codex", $0) }, wait: wait, running: { !recorded().isEmpty })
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

}
