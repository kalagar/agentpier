import SwiftUI

extension SessionHistory {
    /// Side chats: the questions of a tab, what each agent gets, and what is saved.
    @MainActor
    static func checkSideChats(in folder: URL, stub: (_ agent: String, _ script: String) -> Void, wait: (() -> Bool) -> Void, running: @escaping () -> Bool) {
        let accounts = AccountRegistry.accounts, days = DaysLog.fileURL
        AccountRegistry.accounts = AccountRegistry.builtIn
            + [AccountConfig(id: "codex-two", provider: .codex, label: "Codex Two", home: folder.appendingPathComponent("two").path)]
        DaysLog.fileURL = folder.appendingPathComponent("side-days.txt")
        defer { (AccountRegistry.accounts, DaysLog.fileURL) = (accounts, days) }

        checkSideQuestions(wait: wait)
        checkSideKeys(wait: wait)
        checkSideTabsSaved(in: folder)
        checkClaudeAside(in: folder, stub: { stub("claude", $0) }, wait: wait)
        checkCodexAside(in: folder, stub: { stub("codex", $0) }, wait: wait)
        wait { !running() }
    }

    @MainActor
    private static func checkSideQuestions(wait: (() -> Bool) -> Void) {
        var asked: [(question: String, past: [SideChat.Past])] = []
        let chat = SideChat { question, past in
            asked.append((question, past))
            switch question {
            case "slow": try await Task.sleep(for: .seconds(60)); return "late"
            case "bad" where asked.count < 4: throw ProcessError.failed("No luck")
            default: return "re: \(question)"
            }
        }
        precondition(!chat.send(" \n") && chat.exchanges.isEmpty)
        precondition(chat.send(" one ") && chat.busy && !chat.send("too soon"))
        wait { !chat.busy }
        precondition(chat.send("bad"))
        wait { !chat.busy }
        precondition(chat.exchanges.map(\.question) == ["one", "bad"] && chat.exchanges[0].answer == "re: one")
        precondition(chat.exchanges[1].failure == "No luck" && chat.exchanges[1].answer == nil)

        // The next question does not get one without an answer. Then the failed one is not the last.
        precondition(chat.send("two"))
        wait { !chat.busy }
        precondition(asked[2].past == [.init(question: "one", answer: "re: one")])
        chat.askAgain()
        precondition(!chat.busy && asked.count == 3)

        // Asked again, it is the same question, not a new one.
        precondition(chat.send("slow"))
        let timeout = SideChat.timeout
        chat.stop()
        precondition(!chat.busy)
        SideChat.timeout = .milliseconds(50)
        defer { SideChat.timeout = timeout }
        let late = SideChat { _, _ in try await Task.sleep(for: .seconds(60)); return "late" }
        precondition(late.send("q"))
        wait { !late.busy }
        precondition(late.exchanges[0].failure == "The answer took too long.")
        late.askAgain()
        precondition(late.busy && late.exchanges.count == 1 && late.exchanges[0].failure == nil)
        late.stop()
    }

    /// Command-Return is a new line in the box, and Return asks.
    @MainActor
    private static func checkSideKeys(wait: (() -> Bool) -> Void) {
        let chat = SideChat { _, _ in "ok" }, panel = SidePanel()
        let tab = SideTab(.sideChat, in: Project(path: "/nonexistent/keys", lastOpened: nil, isFavorite: false), sideChat: (chat: chat, number: 1))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 500), styleMask: .titled,
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = NSHostingView(rootView: SideChatView(tab: tab, chat: chat, agent: AgentID(rawValue: "claude"), panel: panel))
        panel.focus(tab)
        wait { window.firstResponder is NSTextView }
        let field = window.firstResponder as! NSTextView
        RunLoop.main.run(until: .now + 0.2) // The focus reaches the view a step later.
        func press(_ flags: NSEvent.ModifierFlags) {
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                                         windowNumber: window.windowNumber, context: nil, characters: "\r",
                                         charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36)!
            if flags.contains(.command) { precondition(window.performKeyEquivalent(with: event)) } else { window.sendEvent(event) }
            RunLoop.main.run(until: .now + 0.05)
        }
        field.insertText("one", replacementRange: field.selectedRange())
        press(.command)
        field.insertText("two", replacementRange: field.selectedRange())
        precondition(chat.draft == "one\ntwo" && chat.exchanges.isEmpty, chat.draft)
        press([])
        wait { !chat.busy }
        precondition(chat.exchanges.map(\.question) == ["one\ntwo"] && chat.draft.isEmpty)
    }

    /// The row and the menu, and that no question reaches the disk.
    @MainActor
    private static func checkSideTabsSaved(in folder: URL) {
        let project = Project(path: "/nonexistent/aside", lastOpened: nil, isFavorite: false)
        let new = unstarted(in: project)
        precondition(!new.offers(.sideChat) && new.offers(.terminal))
        let chat = Session(id: UUID(), agent: AgentID(rawValue: "codex"), project: project, preference: LaunchPreference(),
                           chat: DeferredChat(restoring: "c1", agent: AgentID(rawValue: "codex"), project: project) { _ in preconditionFailure("started") })
        precondition(chat.offers(.sideChat))
        let tabs = (0..<3).map { _ in
            let tab = SideTab(.sideChat, in: project, sideChat: chat.newSideChat())
            chat.add(tab)
            return tab
        }
        precondition(tabs.map(\.name) == ["Side chat", "Side chat 2", "Side chat 3"] && tabs[1].spokenName == "Side chat 2")
        precondition(chat.saved.side == nil)
        let changes = SideTab(.changes, in: project)
        chat.add(changes)
        chat.close(tabs[0])
        precondition(chat.newSideChat().number == 4) // Never the name of one that is open.

        let store = SessionStore(folder: folder.appendingPathComponent("aside"))
        store.open(project)
        store.add(chat)
        tabs[1].sideChat!.draft = "SECRET-DRAFT"
        precondition(tabs[1].sideChat!.send("SECRET-QUESTION"))
        store.save()
        precondition(chat.saved.side == [SavedSideTab(id: changes.id, type: "changes")])
        for file in try! FileManager.default.contentsOfDirectory(at: folder.appendingPathComponent("aside"), includingPropertiesForKeys: nil) {
            precondition(!((try? String(contentsOf: file, encoding: .utf8)) ?? "").contains("SECRET"), file.path)
        }
        store.close(chat)
        precondition(!tabs[1].sideChat!.busy)
    }

    /// Asks once and gives the answer, or the reason why there is none.
    @MainActor
    private static func result(_ wait: (() -> Bool) -> Void, _ ask: @escaping @MainActor () async throws -> String) -> (answer: String?, failure: String?) {
        var result: Result<String, Error>?
        Task { do { result = .success(try await ask()) } catch { result = .failure(error) } }
        wait { result != nil }
        switch result! {
        case .success(let answer): return (answer, nil)
        case .failure(let error): return (nil, error.localizedDescription)
        }
    }

    private static func json(_ log: URL) -> [[String: Any]] {
        ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n")
            .compactMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }
    }

    @MainActor
    private static func checkClaudeAside(in folder: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void) {
        let log = folder.appendingPathComponent("aside-log"), started = folder.appendingPathComponent("aside-start")
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let work = AgentID(rawValue: "claude-work"), past = [SideChat.Past(question: "q1", answer: "a1")]
        let copy = ConversationCopy(agent: work, project: project, conversation: "c1", model: "opus", tab: UUID())
        func claude(_ script: String) {
            try? FileManager.default.removeItem(at: log)
            stub(#"""
            { echo "home=$CLAUDE_CONFIG_DIR"; for word in "$@"; do echo "[$word]"; done; } > '\#(started.path)'
            answer() { echo '{"type":"control_response","response":{"subtype":"success","request_id":"'$1'","response":{"response":"'"$2"'","synthetic":'${3:-false}'}}}'; }
            while IFS= read -r line; do
              printf '%s\n' "$line" >> '\#(log.path)'
              id=$(printf '%s' "$line" | sed 's/.*"request_id":"\([^"]*\)".*/\1/')
              case "$line" in
              \#(script)
              esac
            done
            """#)
        }

        // A copy: its own process, no tools, and nothing saved.
        claude(#"""
        *side_question*) echo '{"type":"control_request","request_id":"tool","request":{"subtype":"can_use_tool","tool_name":"Bash"}}';;
              *deny*) answer ask PLUM;;
        """#)
        precondition(result(wait) { try await copy.ask("q2", past) }.answer == "PLUM")
        let words = try! String(contentsOf: started, encoding: .utf8)
        precondition(words.hasPrefix("home=\(NSHomeDirectory())/.claude-work\n"), words)
        for option in ["[--resume]\n[c1]\n", "[--fork-session]", "[--no-session-persistence]", "[--strict-mcp-config]", "[--tools]\n[]\n",
                       "[--model]\n[opus]\n", #"[{"disableAllHooks":true}]"#] { precondition(words.contains(option), "\(option) in \(words)") }
        precondition(!words.contains("permission"))
        let sent = json(log), request = sent[1]["request"] as! [String: Any]
        precondition(request["subtype"] as? String == "side_question" && (request["question"] as! String).contains("<user>q1</user>\n<you>a1</you>\n</side_chat>") && (request["question"] as! String).hasSuffix("\n\nq2"))
        precondition(ConversationCopy.claudeRequest("q", [])["question"] as? String == "q")
        precondition(!sent.contains { $0["type"] as? String == "user" })

        // Claude Code's own words are no answer, and neither is an end.
        claude("*side_question*) answer ask '(API error: Not logged in · Please run /login)' true;;")
        precondition(result(wait) { try await copy.ask("q", []) }.failure == "Not logged in · Please run /login")
        claude("*side_question*) echo 'It broke' >&2; exit 1;;")
        precondition(result(wait) { try await copy.ask("q", []) }.failure == "It broke")
        claude("*side_question*) exit 0;;")
        precondition(result(wait) { try await copy.ask("q", []) }.failure == "Claude stopped before it answered.")

        // A Claude Code without side questions gets a normal message in the same copy.
        let unsupported = #"echo '{"type":"control_response","response":{"subtype":"error","request_id":"'$id'","error":"Unsupported","error_code":"unsupported_request"}}';;"#
        claude("*side_question*) \(unsupported)\n" + #"*'"type":"user"'*) echo '{"type":"result","subtype":"success","is_error":false,"result":"PLAIN"}';;"#)
        precondition(result(wait) { try await copy.ask("q2", past) }.answer == "PLAIN")
        let plain = (json(log).last!["message"] as! [String: Any])["content"] as! String
        precondition(plain == ConversationCopy.plainText("q2", past) && plain.contains("You have no tools here."))
        claude("*side_question*) \(unsupported)\n" + #"*'"type":"user"'*) echo '{"type":"result","subtype":"success","is_error":true,"result":"Limit reached"}';;"#)
        precondition(result(wait) { try await copy.ask("q", []) }.failure == "Limit reached")

        // Quitting leaves no time for the main queue, so the process must end at once.
        claude("*side_question*) sleep 30;;")
        let quit = SideChat { try await copy.ask($0, $1) }
        precondition(quit.send("q"))
        let pid = { () -> pid_t? in
            (try? FileManager.default.contentsOfDirectory(atPath: AgentRecords.folder.path))?.first.flatMap { pid_t($0.dropLast(5)) }
        }
        wait { json(log).count == 2 }
        let process = pid()!
        precondition(AgentRecords.record(of: process, tab: copy.tab) != nil)
        quit.stop()
        usleep(300_000)
        precondition(AgentRecords.record(of: process, tab: copy.tab) == nil)
        wait { pid() == nil }

        // A running chat answers itself, and nothing of it reaches the conversation.
        claude(#"""
        *'"question":"wait"'*) ;;
              *'"question":"end"'*) exit 0;;
              *'"question":"old"'*) echo '{"type":"control_response","response":{"subtype":"error","request_id":"'$id'","error":"Unsupported control request subtype: side_question"}}';;
              *'side question about the conversation'*) echo '{"type":"result","subtype":"success","is_error":false,"result":"COPY"}';;
              *side_question*) answer "$id" BESIDE;;
              *cancel_request*) echo '{"type":"assistant","message":{"content":[{"type":"text","text":"cancelled"}]}}';;
              *'"type":"user"'*) echo '{"type":"system","subtype":"init","session_id":"c9"}'; echo '{"type":"assistant","message":{"content":[{"type":"text","text":"at work"}]}}';;
        """#)
        let chat = DeferredChat(project: project) {
            try ClaudeChat(agent: work, directory: project.path, arguments: [], prompt: $0, tab: UUID())
        }
        let session = Session(id: UUID(), agent: work, project: project, preference: LaunchPreference(), chat: chat)
        precondition(chat.send("first"))
        wait { chat.items.count == 2 }
        precondition(result(wait) { try await session.askAside("what?", past) }.answer == "BESIDE")
        precondition(chat.items.map(\.text) == ["first", "at work"] && chat.busy && chat.approvals.isEmpty)
        precondition(!(try! String(contentsOf: started, encoding: .utf8)).contains("fork-session")) // No second process.

        // A running chat that cannot do it leaves it to a copy, and does not get the message itself.
        precondition(result(wait) { try await session.askAside("old", []) }.answer == "COPY")
        precondition(try! String(contentsOf: started, encoding: .utf8).contains("[--resume]\n[c9]\n[--fork-session]"))
        precondition(json(log).filter { $0["type"] as? String == "user" }.count == 2) // The first message, and one to the copy.
        precondition(chat.items.map(\.text) == ["first", "at work"] && chat.busy)

        // Closing the tab takes the question back; the chat goes on.
        let side = SideTab(.sideChat, in: project, sideChat: session.newSideChat())
        session.add(side)
        precondition(side.sideChat!.send("wait"))
        wait { json(log).contains { ($0["request"] as? [String: Any])?["question"] as? String == "wait" } }
        session.close(side)
        wait { chat.items.last?.text == "cancelled" }
        precondition(chat.busy && !chat.ended)
        precondition(result(wait) { try await session.askAside("end", []) }.failure == "Claude stopped before it answered.")
        wait { chat.ended }
    }

    @MainActor
    private static func checkCodexAside(in folder: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void) {
        let log = folder.appendingPathComponent("aside-log"), started = folder.appendingPathComponent("aside-start")
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false), two = AgentID(rawValue: "codex-two")
        func codex(servers: String = #"{"files":{},"aws-mcp":{}}"#, ephemeral: Bool = true, sandbox: String = "readOnly", _ script: String) {
            try? FileManager.default.removeItem(at: log)
            stub(#"""
            { echo "home=$CODEX_HOME"; for word in "$@"; do echo "[$word]"; done; } > '\#(started.path)'
            item() { echo '{"method":"item/'$1'","params":{"threadId":"copy","item":{"type":"'$2'","text":"'"$3"'"}}}'; }
            finish() { echo '{"method":"turn/completed","params":{"threadId":"copy","turn":{"id":"t","status":"'$1'","error":'"${2:-null}"'}}}'; }
            while IFS= read -r line; do
              printf '%s\n' "$line" >> '\#(log.path)'
              id=$(printf '%s' "$line" | sed 's/.*"id":\([0-9]*\).*/\1/')
              case "$line" in
              *'"method":"initialize"'*) echo '{"id":'$id',"result":{}}';;
              *config?/read*) echo '{"id":'$id',"result":{"config":{"mcp_servers":\#(servers)}}}';;
              *thread?/fork*) echo '{"id":'$id',"result":{"thread":{"id":"copy","ephemeral":\#(ephemeral)},"sandbox":{"type":"\#(sandbox)"}}}';;
              *turn?/start*) echo '{"id":'$id',"result":{"turn":{"id":"t"}}}'
              \#(script);;
              esac
            done
            """#)
        }
        func parameters(_ method: String) -> [String: Any]? { json(log).first { $0["method"] as? String == method }?["params"] as? [String: Any] }
        let copy = ConversationCopy(agent: two, project: project, conversation: "c1", model: "m", effort: "high", tab: UUID())
        func ask(_ past: [SideChat.Past] = []) -> (answer: String?, failure: String?) { result(wait) { try await copy.ask("Why?", past) } }

        // The last message counts, and only the copy's.
        codex(#"""
        echo '{"method":"turn/completed","params":{"threadId":"other","turn":{"status":"failed"}}}'
              item completed agentMessage 'I will look'; item completed agentMessage PLUM; finish completed
        """#)
        precondition(ask([.init(question: "q1", answer: "a1")]).answer == "PLUM")
        let words = try! String(contentsOf: started, encoding: .utf8)
        precondition(words.hasPrefix("home=\(folder.appendingPathComponent("two").path)\n"))
        for limit in ["features.apps=false", "features.plugins=false", "features.hooks=false", "features.multi_agent=false", "notify=[]", #"web_search="disabled""#] {
            precondition(words.contains("[-c]\n[\(limit)]"), limit)
        }
        let fork = parameters("thread/fork")!, turn = parameters("turn/start")!
        precondition(fork["threadId"] as? String == "c1" && fork["ephemeral"] as? Bool == true && fork["cwd"] == nil)
        precondition(fork["sandbox"] as? String == "read-only" && fork["approvalPolicy"] as? String == "never")
        precondition(fork["config"] as? [String: Bool] == ["mcp_servers.files.enabled": false, "mcp_servers.aws-mcp.enabled": false])
        precondition(turn["threadId"] as? String == "copy" && (turn["environments"] as? [Any])?.isEmpty == true)
        precondition(turn["model"] as? String == "m" && turn["effort"] as? String == "high")
        let text = (turn["input"] as! [[String: Any]])[0]["text"] as! String
        precondition(text.contains("<user>q1</user>\n<you>a1</you>\n</side_chat>") && text.hasSuffix("\n\nWhy?"))
        precondition(!json(log).contains { ["thread/resume", "thread/start"].contains($0["method"] as? String) })

        // Failures. Nothing is asked where a tool could be left on.
        codex(#"finish failed '{"message":"Usage limit reached"}'"#)
        precondition(ask().failure == "Usage limit reached")
        codex("item started mcpToolCall; item completed agentMessage done; finish completed")
        precondition(ask().failure == "Codex tried to use a tool, which a side chat does not allow.")
        codex("exit 0")
        precondition(ask().failure == "Codex stopped before it answered.")
        codex(servers: #"{"my.server":{}}"#, "exit 0")
        precondition(ask().failure?.contains("my.server") == true && parameters("thread/fork") == nil)
        codex(ephemeral: false, "exit 0")
        precondition(ask().failure?.contains("temporary copy") == true && parameters("turn/start") == nil)
        codex(sandbox: "workspaceWrite", "exit 0")
        precondition(ask().failure?.contains("temporary copy") == true && parameters("turn/start") == nil)

        // An approval is refused, without a card.
        codex(#"""
        echo '{"id":77,"method":"item/commandExecution/requestApproval","params":{}}'; IFS= read -r line; printf '%s\n' "$line" >> '\#(log.path)'
              item completed agentMessage no; finish completed
        """#)
        precondition(ask().answer == "no" && json(log).contains { $0["id"] as? Int == 77 && $0["error"] != nil })

        // From the tab of a chat that has not run yet: it stays that way.
        codex("item completed agentMessage PLUM; finish completed")
        let chat = DeferredChat(restoring: "c1", agent: two, project: project) { _ in preconditionFailure("started") }
        chat.restored(Loaded())
        let session = Session(id: UUID(), agent: two, project: project, preference: LaunchPreference(), chat: chat)
        precondition(result(wait) { try await session.askAside("Why?", []) }.answer == "PLUM" && !chat.started && chat.items.isEmpty)
    }
}
