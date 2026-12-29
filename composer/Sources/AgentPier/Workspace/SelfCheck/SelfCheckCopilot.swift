import Foundation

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
        func start(_ resume: String? = nil) -> CopilotChat {
            CopilotChat(directory: folder.path, model: nil, effort: nil, prompt: "next", tab: UUID(), resuming: resume)
        }
        stub(initialize + "\n" + #"""
            echo '{"jsonrpc":"2.0","id":2,"result":{"sessionId":"fixture"}}'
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
            read -r line
            echo '{"jsonrpc":"2.0","id":4,"result":{"stopReason":"end_turn"}}'
            while read -r line; do :; done
            """#)
        let resumed = start("fixture")
        wait { !resumed.busy }
        precondition(resumed.items.map(\.text) == ["remember", "Lantern", "next"], "\(resumed.items.map(\.text))")
        resumed.stop()

        stub(initialize + "\n" + #"""
            echo '{"jsonrpc":"2.0","id":2,"error":{"code":-32000,"message":"Authentication required"}}'
            """#)
        let signedOut = start()
        var returned: [Draft] = []
        signedOut.onReturned = { drafts, _ in returned += drafts }
        wait { !signedOut.busy }
        precondition(returned == ["next"] && !signedOut.answered && signedOut.items.last?.text.contains("copilot login") == true)
        signedOut.stop()

        let stopped = start()
        var stoppedDrafts: [Draft] = []
        stopped.onReturned = { drafts, _ in stoppedDrafts += drafts }
        stopped.interrupt()
        precondition(stoppedDrafts == ["next"] && stopped.items.isEmpty && !stopped.busy)
        stopped.stop()
    }
}
