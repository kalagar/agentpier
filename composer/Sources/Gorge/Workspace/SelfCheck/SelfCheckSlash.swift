import Foundation

extension SessionHistory {
    /// Claude's slash commands: the list, one message per command, its reply,
    /// and what happens to a command that cannot run.
    @MainActor
    static func checkSlashCommands(in root: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void) {
        precondition(ClaudeChat.commandName(in: " /team:review src") == "team:review" && ClaudeChat.commandName(in: "/vim") == "vim")
        precondition(["/Users/me/a.txt", "$5", "/", "see /vim", "", "//x"].allSatisfy { ClaudeChat.commandName(in: $0) == nil })
        precondition(ClaudeChat.refusedCommand(in: "/x isn't available in this environment.") == "x")
        precondition(ClaudeChat.refusedCommand(in: "That isn't available in this environment.") == nil)

        let folder = root.appendingPathComponent("slash")
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let days = DaysLog.fileURL, agent = AgentID.allCases[0]
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        defer {
            DaysLog.fileURL = days
            try? FileManager.default.removeItem(at: folder)
        }
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let log = folder.appendingPathComponent("log")

        /// A stub that lists a project command and a plugin command, and answers each message with the lines.
        func answer(_ lines: [String], account: String = #"{}"#) {
            try? FileManager.default.removeItem(at: log)
            let list = #"{"type":"control_response","response":{"subtype":"success","request_id":"ID","response":{"commands":[{"name":"team:review","description":"Review"},{"name":"status","description":"Mine (project)"}]}}}"#
                .replacingOccurrences(of: #""response":{"commands""#, with: #""response":{"account":\#(account),"commands""#)
            stub("""
                while IFS= read -r line; do printf '%s\\n' "$line" >> '\(log.path)'; case $line in
                *'"subtype":"initialize"'*) id=$(printf '%s' "$line" | sed 's/.*"request_id":"\\([^"]*\\)".*/\\1/'); echo '\(list)' | sed "s/\\"ID\\"/\\"$id\\"/";;
                *'"role":"user"'*)
                \(lines.map { "echo '\($0.replacingOccurrences(of: "'", with: "'\\''"))'" }.joined(separator: "\n"))
                ;; esac; done
                """)
        }
        func sent() -> [Any] {
            ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n")
                .compactMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }
                .compactMap { ($0["message"] as? [String: Any])?["content"] }
        }
        func start(_ draft: Draft) -> Session {
            let chat = DeferredChat(project: project) { try ClaudeChat(agent: agent, directory: folder.path, arguments: [], prompt: $0, tab: UUID()) }
            let session = Session(id: UUID(), agent: agent, project: project, preference: LaunchPreference(), chat: chat)
            precondition(chat.send(draft))
            return session
        }
        let begin = #"{"type":"system","subtype":"init","session_id":"s"}"#
        func reply(_ text: String) -> String { #"{"type":"assistant","message":{"id":"m","content":[{"type":"text","text":"\#(text)"}]}}"# }
        func result(_ text: String, turns: Int = 0) -> String { #"{"type":"result","is_error":false,"num_turns":\#(turns),"result":"\#(text)"}"# }
        func said(_ tab: Session) -> [String] { tab.chat.items.filter { $0.kind != .info }.map(\.text) }

        // The list, with the plugin's name. A project's own command is not held back.
        answer([])
        var list: [Suggestion]?
        Task { list = await SuggestionCatalog.load(agent: agent, directory: folder.path, inLauncher: false) }
        wait { list != nil }
        precondition(SuggestionCatalog.matches("/", in: list!).map(\.name) == ["/team:review", "/status"])
        precondition(ClaudeChat.unsendable("/status", agent: agent, directory: folder.path) == nil)

        // The key's source, by name. An account without one takes the warning away.
        for (account, source) in [(#"{"apiKeySource":"ANTHROPIC_API_KEY"}"#, "ANTHROPIC_API_KEY"), (#"{}"#, nil)] as [(String, String?)] {
            answer([], account: account)
            var read = false
            Task { _ = await SuggestionCatalog.load(agent: agent, directory: folder.path, inLauncher: false, force: true); read = true }
            wait { read && KeySources.shared.source(agent, folder.path) == source }
        }

        // One message with all the arguments, and one reply, local or streamed.
        let streamed = [
            #"{"type":"stream_event","event":{"type":"message_start","message":{"id":"m"}}}"#,
            #"{"type":"stream_event","event":{"type":"content_block_start","content_block":{"type":"text"}}}"#,
            #"{"type":"stream_event","event":{"type":"content_block_delta","delta":{"text":"Done"}}}"#,
        ]
        for lines in [[reply("Done"), result("Done")], streamed + [reply("Done"), result("Done", turns: 1)]] {
            answer([begin] + lines)
            let tab = start("/team:review src  --all /x")
            wait { !tab.busy }
            precondition(sent() as! [String] == ["/team:review src  --all /x"])
            precondition(said(tab) == ["/team:review src  --all /x", "Done"] && tab.chatDraft.isEmpty)
            tab.stop()
        }

        // The command stays first, before the file and the image.
        let image = Attachment(path: testImage(in: folder, "i.png")), file = Attachment(path: testFile(in: folder, "f.txt"))
        answer([begin, reply("Done"), result("Done")])
        var tab = start(Draft(text: "/team:review src", attachments: [image, file]))
        wait { !tab.busy }
        precondition((sent()[0] as! [[String: Any]])[0]["text"] as! String == "/team:review src\n\nAttached files:\n- \(file.path)")
        tab.stop()

        // Unknown names, paths and amounts go as typed.
        for text in ["/nonexistent-cmd abc", "/Users/me/a.txt", "$5"] {
            answer([begin, reply("Done"), result("Done", turns: 1)])
            tab = start(Draft(text: text))
            wait { !tab.busy }
            precondition(sent() as! [String] == [text] && tab.chatDraft.isEmpty)
            tab.stop()
        }

        // Claude refuses: its reason shows, and the message is back. Nothing goes again.
        let refusal = "/later isn't available in this environment."
        answer([begin, reply(refusal), result(refusal)])
        tab = start(Draft(text: "/later now", attachments: [image, file]))
        wait { !tab.busy }
        precondition(said(tab) == [refusal] && tab.chatDraft == "/later now" && tab.chatAttachments == [image, file])
        precondition(sent().count == 1 && !tab.chat.ended)
        tab.stop()
        // Two commands before Claude opens a turn: the second one, refused, comes back too.
        let second = [begin, reply("Done"), result("Done"), begin,
                      #"{"type":"result","is_error":false,"num_turns":0,"result":"/later isn\u0027t available in this environment."}"#]
            .map { "echo '\($0)'" }.joined(separator: "\n")
        stub("read -r _; read -r _; read -r _\n\(second)\ncat >/dev/null")
        tab = start("/team:review src")
        precondition(tab.chat.send("/later two"))
        wait { !tab.busy && !tab.chatDraft.isEmpty }
        precondition(tab.chatDraft == "/later two")
        tab.stop()

        // A terminal command that was not held back also says where it runs.
        let vim = "/vim isn't available in this environment."
        SuggestionCatalog.forget()
        answer([begin, reply(vim), result(vim)])
        tab = start("/vim")
        wait { !tab.busy }
        precondition(said(tab) == [vim, ClaudeChat.terminalHint("vim")] && tab.chatDraft == "/vim")
        tab.stop()

        // With the list, a terminal command is not sent: as the first message, and later.
        answer([begin, reply("Done"), result("Done")])
        list = nil
        Task { list = await SuggestionCatalog.load(agent: agent, directory: folder.path, inLauncher: false) }
        wait { list != nil }
        try? FileManager.default.removeItem(at: log)
        let unstarted = DeferredChat(project: project) { try ClaudeChat(agent: agent, directory: folder.path, arguments: [], prompt: $0, tab: UUID()) }
        precondition(!unstarted.send("/vim") && !unstarted.started && unstarted.items.map(\.text) == [ClaudeChat.terminalHint("vim")])
        tab = start("hello")
        wait { !tab.busy }
        precondition(!tab.chat.send("/vim") && !tab.busy && tab.chat.items.last!.text == ClaudeChat.terminalHint("vim"))
        precondition(tab.chat.send("bye"))
        wait { sent().count == 2 && !tab.busy }
        precondition(sent() as! [String] == ["hello", "bye"])
        tab.stop()

        // A listed command that the running session refuses may need a new chat.
        let stale = "/team:review isn't available in this environment."
        answer([begin, reply(stale), result(stale)])
        tab = start("/team:review")
        wait { !tab.busy }
        precondition(said(tab).last == "/team:review may need a new chat. This one stays open." && !tab.chat.ended)
        tab.stop()
    }
}
