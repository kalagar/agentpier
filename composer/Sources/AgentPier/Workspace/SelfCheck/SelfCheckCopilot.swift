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
        func start(_ resume: String? = nil) -> CopilotChat {
            CopilotChat(directory: folder.path, model: nil, effort: nil, prompt: "next", tab: UUID(), resuming: resume)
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
            """# + "\n" + choices + #"""
            read -r line
            echo '{"jsonrpc":"2.0","id":4,"result":{"stopReason":"end_turn"}}'
            while read -r line; do :; done
            """#)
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
        let chosen = CopilotChat(directory: folder.path, model: "deep", effort: "high", permission: .assisted,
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
        let gone = CopilotChat(directory: folder.path, model: "gone", effort: nil, prompt: "next", tab: UUID(), resuming: nil)
        var kept: [Draft] = []
        gone.onReturned = { drafts, _ in kept += drafts }
        wait { !gone.busy }
        precondition(kept == ["next"] && gone.items.last?.text == "Invalid modelId")
        precondition(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("sent").path))
        gone.stop()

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
        precondition(replay(refusal(-32002)).missing)
        precondition(replay(refusal(-32000)).unreadable)
    }
}
