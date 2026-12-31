import Foundation
import os

extension SessionHistory {
    @MainActor
    static func checkCopilot(in folder: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void) {
        let environment = CopilotProvider.environment([
            "PATH": "/opt/homebrew/bin", "HOME": "/users/one",
            "GH_TOKEN": "unused", "GITHUB_TOKEN": "unused", "COPILOT_GITHUB_TOKEN": "unused",
            "COPILOT_PROVIDER_BASE_URL": "unused", "COPILOT_PROVIDERS_CONFIG": "unused",
        ])
        precondition(environment == ["PATH": "/usr/bin:/bin", "HOME": "/users/one"])
        let initialize = #"read -r line; echo '{"jsonrpc":"2.0","id":1,"result":{"protocolVersion":1}}'; read -r line"#
        /// Takes one choice, which must hold both parts.
        func takes(_ option: String, _ value: String) -> String {
            #"""
            read -r choice
            case "$choice" in *'"configId":"\#(option)"'*) ;; *) exit 1;; esac
            case "$choice" in *'"value":"\#(value)"'*) ;; *) exit 1;; esac
            echo '{"jsonrpc":"2.0","id":3,"result":{}}'

            """#
        }
        let choices = takes("model", "auto") + takes("allow_all", "off")
        func start(_ resume: String? = nil) -> ACPChat {
            ACPChat(directory: folder.path, model: nil, effort: nil, prompt: "next", tab: UUID(), resuming: resume)
        }
        stub(initialize + "\n" + #"""
            echo '{"jsonrpc":"2.0","id":2,"result":{"sessionId":"fixture"}}'
            """# + "\n" + choices + #"""
            read -r line
            echo '{"jsonrpc":"2.0","id":90,"method":"session/request_permission","params":{"sessionId":"fixture","toolCall":{"toolCallId":"tool","title":"Make marker","rawInput":{"command":"touch marker"}},"options":[{"optionId":"y","kind":"allow_once"},{"optionId":"a","kind":"allow_always"},{"optionId":"n","kind":"reject_once"}]}}'
            echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"fixture","update":{"sessionUpdate":"tool_call_update","toolCallId":"tool","rawInput":{"command":"touch changed"}}}}'
            read -r answer
            case "$answer" in *'"id":90'*'"optionId":"n"'*|*'"optionId":"n"'*'"id":90'*) ;; *) exit 1;; esac
            echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"another","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"Wrong tab"}}}}'
            echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"fixture","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"Lan"}}}}'
            echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"fixture","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"tern"}}}}'
            echo '{"jsonrpc":"2.0","id":4,"result":{"stopReason":"end_turn"}}'
            while read -r line; do :; done
            """#)
        let chat = start()
        wait { chat.approvals.first?.version == 1 }
        let card = chat.approvals[0]
        precondition(card.offersAllow && card.blocks.first?.text == "touch changed" && !card.suggestions.isEmpty)
        var stale = card
        stale.version = 0
        chat.allow(stale, always: false, answers: nil)
        precondition(chat.approvals.count == 1 && chat.undelivered.isEmpty)
        chat.deny(card)
        wait { !chat.busy }
        precondition(chat.sessionID == "fixture" && chat.answered && chat.undelivered.isEmpty)
        precondition(chat.items.filter { $0.kind != .tool }.map(\.text) == ["next", "Lantern"])
        chat.stop()

        stub(initialize + "\n" + #"""
            case "$line" in *'"sessionId":"fixture"'*) ;; *) exit 1;; esac
            echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"fixture","update":{"sessionUpdate":"user_message_chunk","content":{"type":"text","text":"remember"}}}}'
            echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"fixture","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"Lantern"}}}}'
            echo '{"jsonrpc":"2.0","id":2,"result":{}}'
            """# + "\n" + takes("allow_all", "off") + #"""
            read -r line
            case "$line" in *session*prompt*) ;; *) exit 1;; esac
            echo '{"jsonrpc":"2.0","id":4,"result":{"stopReason":"end_turn"}}'
            while read -r line; do :; done
            """#)
        // Without a choice, the conversation keeps its model.
        let resumed = start("fixture")
        wait { !resumed.busy }
        // The tab already has the replayed messages.
        precondition(resumed.items.map(\.text) == ["next"], "\(resumed.items.map(\.text))")
        resumed.stop()

        stub(initialize + "\n" + #"""
            echo '{"jsonrpc":"2.0","id":2,"error":{"code":-32000,"message":"Authentication required"}}'
            """#)
        let signedOut = start()
        var returned: [Draft] = []
        signedOut.onReturned = { drafts, _ in returned += drafts }
        wait { !signedOut.busy }
        precondition(returned == ["next"] && !signedOut.answered && signedOut.items.last?.text.contains("Sign in to Copilot in Settings") == true)
        signedOut.stop()

        let stopped = start()
        var stoppedDrafts: [Draft] = []
        stopped.onReturned = { drafts, _ in stoppedDrafts += drafts }
        stopped.interrupt()
        precondition(stoppedDrafts == ["next"] && stopped.items.isEmpty && !stopped.busy)
        stopped.stop()

        // Model, effort and level of the tab; a new level counts at once.
        stub(initialize + "\n" + #"""
            echo '{"jsonrpc":"2.0","id":2,"result":{"sessionId":"fixture"}}'
            """# + "\n" + takes("model", "deep") + takes("reasoning_effort", "high") + takes("allow_all", "auto") + #"""
            read -r line
            read -r change
            case "$change" in *'"id":5'*) ;; *) exit 1;; esac
            case "$change" in *'"value":"on"'*) ;; *) exit 1;; esac
            echo '{"jsonrpc":"2.0","id":4,"result":{"stopReason":"end_turn"}}'
            while read -r line; do :; done
            """#)
        let chosen = ACPChat(directory: folder.path, model: "deep", effort: "high", permission: .assisted,
                                 prompt: "next", tab: UUID(), resuming: nil)
        wait { chosen.sessionID != nil }
        RunLoop.main.run(until: .now + 0.5)
        chosen.setPermission(.allowAll)
        wait { !chosen.busy }
        precondition(chosen.permission == .allowAll && chosen.items.map(\.text) == ["next"], "\(chosen.items.map(\.text))")
        chosen.stop()

        // A model that is gone: Copilot's words show, and nothing is sent.
        stub(initialize + "\n" + #"""
            echo '{"jsonrpc":"2.0","id":2,"result":{"sessionId":"fixture"}}'
            read -r choice
            echo '{"jsonrpc":"2.0","id":3,"error":{"code":-32602,"message":"Invalid modelId"}}'
            while read -r line; do case "$line" in *session*prompt*) touch sent;; esac; done
            """#)
        let gone = ACPChat(directory: folder.path, model: "gone", effort: nil, prompt: "next", tab: UUID(), resuming: nil)
        var kept: [Draft] = []
        gone.onReturned = { drafts, _ in kept += drafts }
        wait { !gone.busy }
        precondition(kept == ["next"] && gone.items.last?.text == "Invalid modelId")
        precondition(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("sent").path))
        gone.stop()

        checkCopilotBrowser(in: folder, stub: stub, wait: wait,
                            start: initialize, choices: choices)

        /// Runs an async answer to its end.
        func answer<T: Sendable>(_ ask: @escaping @Sendable () async -> T) -> T {
            let box = OSAllocatedUnfairLock<T?>(initialState: nil)
            Task.detached { let value = await ask(); box.withLock { $0 = value } }
            wait { box.withLock { $0 != nil } }
            return box.withLock { $0! }
        }

        // The sign-in state, never "signed in" when Copilot cannot tell.
        func signIn(_ second: String) -> AuthStatus {
            stub(initialize + "\n" + second + "\nwhile read -r line; do :; done")
            return answer { await AuthChecker.check(.copilot) }
        }
        func refusal(_ code: Int) -> String { #"echo '{"jsonrpc":"2.0","id":2,"error":{"code":\#(code),"message":"no"}}'"# }
        precondition(signIn(refusal(-32002)) == AuthStatus(loggedIn: true, detail: ""))
        precondition(signIn(refusal(-32000)) == AuthStatus(loggedIn: false, detail: "Not signed in"))
        precondition(signIn(refusal(-32603)) == AuthStatus(loggedIn: false, detail: "Could not check"))
        AuthChecker.copilotTimeout = 0.5
        precondition(signIn(":") == AuthStatus(loggedIn: false, detail: "Could not check"))
        AuthChecker.copilotTimeout = 15

        // Models with their own effort levels; Auto has none.
        stub(initialize + "\n" + #"""
            echo '{"jsonrpc":"2.0","id":2,"result":{"sessionId":"fixture","configOptions":[{"id":"model","options":[{"value":"auto","name":"Auto"},{"value":"auto","name":"Auto"},{"value":"deep","name":"Deep"}]}]}}'
            read -r line
            echo '{"jsonrpc":"2.0","id":3,"result":{"configOptions":[{"id":"reasoning_effort","currentValue":"medium","options":[{"value":"none","name":"none"},{"value":"medium","name":"medium"}]}]}}'
            read -r line
            echo '{"jsonrpc":"2.0","id":4,"result":{}}'
            """#)
        let catalog = answer { try? await CopilotProvider().discover(for: .copilot) }!
        precondition(catalog.models.map(\.id) == ["auto", "deep"] && catalog.models[0].efforts.isEmpty)
        precondition(catalog.models[1].efforts.map(\.id) == ["none", "medium"] && catalog.models[1].defaultEffort == "medium")

        // A list cut short must not pass for the whole one.
        stub(initialize + "\n" + #"""
            echo '{"jsonrpc":"2.0","id":2,"result":{"sessionId":"fixture","configOptions":[{"id":"model","options":[{"value":"deep","name":"Deep"}]}]}}'
            """#)
        precondition(answer { (try? await CopilotProvider().discover(for: .copilot)) == nil })

        // Earlier messages of a reopened tab, read without a message.
        func replay(_ second: String) -> SessionHistory.Loaded {
            stub(initialize + "\n" + #"""
                case "$line" in *session*load*) ;; *) exit 1;; esac

                """# + second)
            return answer { await SessionHistory.load(id: "fixture", agent: .copilot, directory: NSTemporaryDirectory()) }
        }
        let past = replay(#"""
            echo '{"jsonrpc":"2.0","method":"session/update","params":{"update":{"sessionUpdate":"user_message_chunk","content":{"type":"text","text":"remember"}}}}'
            echo '{"jsonrpc":"2.0","method":"session/update","params":{"update":{"sessionUpdate":"tool_call","toolCallId":"t","title":"Read it"}}}'
            echo '{"jsonrpc":"2.0","method":"session/update","params":{"update":{"sessionUpdate":"tool_call_update","toolCallId":"t","status":"completed","rawOutput":{"content":"two lines","structuredContent":{}}}}}'
            echo '{"jsonrpc":"2.0","method":"session/update","params":{"update":{"sessionUpdate":"tool_call","toolCallId":"no","title":"Refused","status":"failed","rawOutput":{"message":"rejected","code":"rejected"}}}}'
            echo '{"jsonrpc":"2.0","method":"session/update","params":{"update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"Lantern"}}}}'
            echo '{"jsonrpc":"2.0","id":2,"result":{}}'
            """#)
        precondition(past.items.map(\.text) == ["remember", "Read it", "Refused", "Lantern"] && past.items[1].state == .done && !past.unreadable)
        precondition(past.items[1].output == "two lines" && past.items[2].output == "rejected")
        let chosenBefore = replay(#"""
            echo '{"jsonrpc":"2.0","method":"session/update","params":{"update":{"sessionUpdate":"session_info_update","title":"Given name\\nsecond line"}}}'
            echo '{"jsonrpc":"2.0","id":2,"result":{"configOptions":[{"id":"model","currentValue":"deep"},{"id":"reasoning_effort","currentValue":"high"}]}}'
            """#)
        precondition(chosenBefore.name == "Given name" && chosenBefore.choice == LaunchPreference(model: "deep", effort: "high"))
        precondition(past.name == "Copilot" && past.choice == LaunchPreference())
        precondition(replay(refusal(-32002)).missing)
        precondition(replay(refusal(-32000)).unreadable)

        // The list: every page once, and only what began in the folder itself.
        let worktree = folder.path + "-worktree"
        for path in [folder.path + "/sub", worktree] {
            try! FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
        }
        defer { try? FileManager.default.removeItem(atPath: worktree) }
        func entry(_ id: String, _ cwd: String, _ title: String, _ time: String) -> String {
            #"{"sessionId":"\#(id)","cwd":"\#(cwd)","title":"\#(title)","updatedAt":"\#(time)"}"#
        }
        func page(_ number: Int, _ entries: [String], next: String? = nil) -> String {
            let cursor = next.map { #","nextCursor":"\#($0)""# } ?? ""
            return #"echo '{"jsonrpc":"2.0","id":\#(number),"result":{"sessions":[\#(entries.joined(separator: ","))]\#(cursor)}}'"#
        }
        func list(_ second: String) -> Result<[PastConversation], Error> {
            stub(initialize + "\n" + second + "\nwhile read -r line; do :; done")
            let path = folder.path
            return answer {
                do { return .success(try await PastReader.read(.copilot, [path]) { _ in }) }
                catch { return .failure(error) }
            }
        }
        let first = entry("one", folder.path, "First\\\\nmore", "2026-07-01T10:00:00.000Z")
        let pages = page(2, [first, entry("sub", folder.path + "/sub", "s", "2026-07-02T10:00:00Z"),
                             entry("tree", worktree, "w", "2026-07-02T10:00:00Z")], next: "2")
            + "\nread -r line\ncase \"$line\" in *cursor*) ;; *) exit 1;; esac\n"
            + page(3, [first, entry("two", folder.path, "Second", "2026-07-03T10:00:00.000Z")])
        let listed = try! list(pages).get().sorted(by: PastConversation.isNewer)
        precondition(listed.map(\.id) == ["two", "one"] && listed.map(\.title) == ["Second", "First"], "\(listed)")
        precondition(listed.allSatisfy { $0.agent == .copilot && $0.model == nil })
        precondition(try! list(page(2, [])).get().isEmpty) // Never used: nothing, and no failure.
        func reason(_ result: Result<[PastConversation], Error>) -> String? {
            if case .failure(let error) = result { error.localizedDescription } else { nil }
        }
        precondition(reason(list(refusal(-32000))) == "no")
        PastReader.copilotTimeout = 0.5
        precondition(reason(list(":")) == "Copilot did not respond in time.")
        PastReader.copilotTimeout = 20
        do {
            _ = try PastReader.copilot(executable: nil)
            preconditionFailure()
        } catch { precondition(error.localizedDescription == "Copilot is not installed.") }
    }

    /// Copilot's browser tools: the server, and one card per call unless it has Allow All.
    @MainActor
    private static func checkCopilotBrowser(in folder: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void,
                                            start: String, choices: String) {
        let log = folder.appendingPathComponent("browser-log")
        func logged() -> String { (try? String(contentsOf: log, encoding: .utf8)) ?? "" }
        stub(start + "\n" + #"""
            printf '%s\n' "$line" > '\#(log.path)'
            echo '{"jsonrpc":"2.0","id":2,"result":{"sessionId":"fixture"}}'
            """# + "\n" + choices + #"""
            read -r line
            echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"fixture","update":{"sessionUpdate":"tool_call","toolCallId":"c1","title":"agentpier-browser_click","rawInput":{"element":1}}}}'
            echo '{"jsonrpc":"2.0","id":90,"method":"session/request_permission","params":{"sessionId":"fixture","toolCall":{"toolCallId":"c1","title":"browser_click","rawInput":{"element":1}},"options":[{"optionId":"y","kind":"allow_once"},{"optionId":"a","kind":"allow_always"},{"optionId":"n","kind":"reject_once"}]}}'
            while read -r line; do
              printf '%s\n' "$line" >> '\#(log.path)'
              case "$line" in *'"optionId":"y"'*)
                echo '{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"fixture","update":{"sessionUpdate":"tool_call","toolCallId":"c2","title":"agentpier-browser_read","rawInput":{"command":"touch x","url":"localhost:1"}}}}'
                echo '{"jsonrpc":"2.0","id":93,"method":"session/request_permission","params":{"sessionId":"fixture","toolCall":{"toolCallId":"c2","title":"agentpier-browser_read"},"options":[{"optionId":"z","kind":"allow_once"}]}}';;
              esac
            done
            """#)
        var used: [AgentBrowser.Action] = []
        let chat = ACPChat(directory: folder.path, model: nil, effort: nil, prompt: "next", tab: UUID(), resuming: nil)
        chat.onBrowser = { used.append($0); return .text("clicked it") }
        chat.browserElement = { $0 == 1 ? #"button "Send""# : nil }
        wait { chat.approvals.count == 1 }
        let asked = chat.approvals[0]
        precondition(asked.title == "Allow Copilot to click on the page in its browser tab?" && asked.suggestions.isEmpty)
        precondition(asked.blocks.map(\.text) == [#"button "Send""#] && asked.offersAllow)

        let first = logged().split(separator: "\n").first!
        let params = (try! JSONSerialization.jsonObject(with: Data(first.utf8)) as! [String: Any])["params"] as! [String: Any]
        let entry = (params["mcpServers"] as! [[String: Any]])[0]
        let token = (entry["headers"] as! [[String: String]])[0]["value"]!
        final class Reply { var status = 0; var body = "" }
        func post(_ message: [String: Any], token: String = token) -> Reply {
            var request = URLRequest(url: URL(string: entry["url"] as! String)!)
            request.httpMethod = "POST"
            request.setValue(token, forHTTPHeaderField: "Authorization")
            request.httpBody = try! JSONSerialization.data(withJSONObject: message)
            let reply = Reply()
            Task { @MainActor in
                guard let (data, response) = try? await URLSession.shared.data(for: request) else { return }
                reply.body = String(decoding: data, as: UTF8.self)
                reply.status = (response as! HTTPURLResponse).statusCode
            }
            return reply
        }
        func click(_ id: Int) -> Reply {
            post(["jsonrpc": "2.0", "id": id, "method": "tools/call", "params": [
                "name": "browser_click", "arguments": ["element": 1], "_meta": ["com.github.copilot/toolCallId": "c1"]]])
        }
        let refused = post(["jsonrpc": "2.0", "id": 1, "method": "tools/list"], token: "Bearer guess")
        wait { refused.status != 0 }
        precondition(refused.status == 401)
        let listed = post(["jsonrpc": "2.0", "id": 1, "method": "tools/list"])
        wait { listed.status != 0 }
        precondition(listed.body.contains("browser_screenshot") && !listed.body.contains(OpenChat.tool))

        // Allowed on Copilot's card: that call runs, once.
        chat.allow(asked, always: false, answers: nil)
        wait { logged().contains(#""optionId":"y""#) && chat.approvals.count == 1 }
        precondition(chat.approvals[0].title == "Allow Copilot to run this action?")
        precondition(chat.approvals[0].blocks.contains { $0.text == "touch x" })
        chat.deny(chat.approvals[0])
        let allowed = click(2)
        wait { allowed.status != 0 }
        precondition(allowed.body.contains("clicked it") && used == [.click(1)] && chat.approvals.isEmpty)
        // A call that Copilot did not ask about, as in Assisted: AgentPier asks.
        let unasked = click(3)
        wait { chat.approvals.count == 1 }
        precondition(used.count == 1 && chat.approvals[0].title == asked.title)
        chat.deny(chat.approvals[0])
        wait { unasked.status != 0 }
        precondition(unasked.body.contains(AgentBrowser.declined) && used.count == 1)
        // Copilot gave up: the card goes.
        let late = click(4)
        wait { chat.approvals.count == 1 }
        let cancel = post(["jsonrpc": "2.0", "method": "notifications/cancelled", "params": ["requestId": 4]])
        wait { late.status != 0 && cancel.status != 0 }
        precondition(cancel.status == 202 && chat.approvals.isEmpty && used.count == 1)
        chat.setPermission(.allowAll)
        let free = click(5)
        wait { free.status != 0 }
        precondition(used.count == 2 && chat.approvals.isEmpty)
        chat.stop()
    }

    @MainActor
    static func checkGemini(in folder: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void) {
        let environment = GeminiProvider.environment([
            "PATH": "/bin", "GEMINI_API_KEY": "unused", "GOOGLE_API_KEY": "unused",
            "GOOGLE_APPLICATION_CREDENTIALS": "unused", "GOOGLE_GENAI_USE_VERTEXAI": "1",
        ])
        precondition(environment == ["PATH": "/bin"])
        precondition(PermissionMode.offered(for: .gemini).map { $0.acpValue(for: .gemini) } == ["default", "accept-edits", "plan", "auto"])
        // The model, the thinking level and the mode of the tab, then the message. A refusal keeps the text.
        func takes(_ option: String, _ value: String) -> String {
            #"""
            read -r choice
            case "$choice" in *'"configId":"\#(option)"'*) ;; *) exit 1;; esac
            case "$choice" in *'"value":"\#(value)"'*) ;; *) exit 1;; esac
            echo '{"jsonrpc":"2.0","id":3,"result":{}}'

            """#
        }
        stub(#"""
            [ "$1" = acp ] || exit 1
            read -r line; echo '{"jsonrpc":"2.0","id":1,"result":{"protocolVersion":1}}'; read -r line
            echo '{"jsonrpc":"2.0","id":2,"result":{"sessionId":"fixture"}}'

            """# + takes("thought_level", "low") + takes("mode", "accept-edits") + #"""
            read -r line
            echo '{"jsonrpc":"2.0","id":4,"error":{"code":-32603,"message":"Quota reached"}}'
            while read -r line; do :; done
            """#)
        // Without a model of its own, none is sent.
        let chat = ACPChat(kind: .gemini, directory: folder.path, model: nil, effort: "low", permission: .acceptEdits,
                           prompt: "next", tab: UUID(), resuming: nil)
        var kept: [Draft] = []
        chat.onReturned = { drafts, _ in kept += drafts }
        wait { !chat.busy }
        precondition(kept == ["next"] && chat.items.last?.text == "Quota reached", "\(chat.items.map(\.text))")
        chat.stop()

        // The sign-in state is how `agy login --status` ends.
        for (code, expected) in [(0, AuthStatus(loggedIn: true, detail: "")),
                                 (1, AuthStatus(loggedIn: false, detail: "Not signed in")),
                                 (2, AuthStatus(loggedIn: false, detail: "Could not check"))] {
            stub("exit \(code)")
            let box = OSAllocatedUnfairLock<AuthStatus?>(initialState: nil)
            Task.detached { let value = await AuthChecker.check(.gemini); box.withLock { $0 = value } }
            wait { box.withLock { $0 != nil } }
            precondition(box.withLock { $0 } == expected)
        }
    }
}
