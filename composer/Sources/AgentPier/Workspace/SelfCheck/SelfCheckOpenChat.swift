import Foundation

extension SessionHistory {
    /// An agent asks for a new chat: a card in every mode, then the app's answer.
    @MainActor
    static func checkOpenChat(in folder: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void) {
        let log = folder.appendingPathComponent("open-log")
        func logged() -> String { (try? String(contentsOf: log, encoding: .utf8)) ?? "" }
        var asked: [String] = []
        var problem: String?

        stub(#"""
        ask() { printf '{"type":"control_request","request_id":"%s","request":%s}\n' "$1" "$2"; }
        call() { ask "$1" "{\"subtype\":\"mcp_message\",\"server_name\":\"agentpier\",\"message\":{\"jsonrpc\":\"2.0\",\"id\":$2,\"method\":\"tools/call\",\"params\":{\"name\":\"open_chat\",\"arguments\":{\"message\":\"$3\"}}}}"; }
        while read -r line; do
          printf '%s\n' "$line" >> '\#(log.path)'
          case "$line" in
            *'"go"'*)
              ask p '{"subtype":"can_use_tool","tool_name":"mcp__agentpier__open_chat","mcp_server":{"name":"agentpier","source":"sdk"},"input":{"message":"one"}}'
              call a 1 one;;
            *'"again"'*) call b 2 two;;
          esac
        done
        """#)
        let claude = try! ClaudeChat(agent: AgentID(rawValue: "claude-personal"), directory: folder.path, arguments: [],
                                     prompt: "go", tab: UUID())
        claude.onOpenChat = { asked.append($0); return problem }
        wait { claude.approvals.count == 1 && logged().contains(#""request_id":"p""#) }
        precondition(logged().contains(#""sdkMcpServers":["agentpier"]"#))
        precondition(claude.approvals[0].toolName == OpenChat.card && claude.approvals[0].blocks[0].text == "one")
        precondition(asked.isEmpty) // Nothing opens before the card is allowed.
        claude.allow(claude.approvals[0], always: false, answers: nil)
        wait { logged().contains(OpenChat.opened) }
        precondition(asked == ["one"] && claude.approvals.isEmpty)
        _ = claude.send("again")
        wait { claude.approvals.count == 1 }
        claude.deny(claude.approvals[0])
        wait { logged().contains(OpenChat.declined) }
        precondition(asked == ["one"])
        claude.stop()
        wait { claude.ended }

        try? FileManager.default.removeItem(at: log)
        stub(#"""
        while read -r line; do
          printf '%s\n' "$line" >> '\#(log.path)'
          id=$(printf '%s' "$line" | sed 's/.*"id":\([0-9]*\).*/\1/')
          case "$line" in
            *'"method":"initialize"'*) echo '{"id":'$id',"result":{}}';;
            *'"method":"thread'*) echo '{"id":'$id',"result":{"thread":{"id":"c1"},"approvalPolicy":"on-request","approvalsReviewer":"user","sandbox":{"type":"workspaceWrite"}}}';;
            *'"method":"turn'*) echo '{"id":'$id',"result":{"turn":{"id":"t1"}}}'
              echo '{"id":90,"method":"item/tool/call","params":{"threadId":"c1","turnId":"t1","callId":"x","tool":"open_chat","arguments":{"message":"three"}}}';;
          esac
        done
        """#)
        asked = []
        problem = "no codex here"
        let codex = CodexChat(agent: AgentID(rawValue: "codex"), directory: folder.path, model: "m", effort: "high",
                              permission: .askForApproval, prompt: "go", tab: UUID())
        codex.onOpenChat = { asked.append($0); return problem }
        wait { codex.approvals.count == 1 }
        precondition(logged().contains(#""experimentalApi":true"#) && logged().contains(#""dynamicTools""#))
        precondition(codex.approvals[0].toolName == OpenChat.card && asked.isEmpty)
        codex.allow(codex.approvals[0], always: false, answers: nil)
        wait { logged().contains("no codex here") } // The agent learns why.
        precondition(asked == ["three"] && logged().contains(#""success":false"#))
        codex.stop()
    }
}
