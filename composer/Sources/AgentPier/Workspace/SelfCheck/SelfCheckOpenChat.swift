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
            *'"look"'*) ask q '{"subtype":"can_use_tool","tool_name":"mcp__agentpier__browser_open","mcp_server":{"name":"agentpier","source":"sdk"},"input":{"url":"localhost:1"}}';;
            *'"allowed"'*) ask c '{"subtype":"mcp_message","server_name":"agentpier","message":{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"browser_open","arguments":{"url":"localhost:1"}}}}';;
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
        // A browser tool runs when Claude calls it; its card is an ordinary one.
        var looked: [AgentBrowser.Action] = []
        claude.onBrowser = { looked.append($0); return .text("page says hi") }
        _ = claude.send("look")
        wait { claude.approvals.count == 1 }
        precondition(claude.approvals[0].title == AgentBrowser.question("browser_open", agent: "Claude") && looked.isEmpty)
        precondition(claude.approvals[0].blocks.map(\.text) == ["localhost:1"] && claude.approvals[0].reason == "")
        claude.deny(claude.approvals[0])
        wait { logged().contains("The user denied this action.") }
        precondition(looked.isEmpty)
        _ = claude.send("allowed")
        wait { logged().contains("page says hi") }
        precondition(looked == [.open("localhost:1")])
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

        // Codex gets the browser tools too, and asks unless it has Full access.
        for level in [PermissionMode.askForApproval, .fullAccess] {
            let open = level == .fullAccess
            stub(#"""
            while read -r line; do
              printf '%s\n' "$line" >> '\#(log.path)'
              id=$(printf '%s' "$line" | sed 's/.*"id":\([0-9]*\).*/\1/')
              case "$line" in
                *'"method":"initialize"'*) echo '{"id":'$id',"result":{}}';;
                *'"method":"thread'*) echo '{"id":'$id',"result":{"thread":{"id":"c1"},"approvalPolicy":"\#(open ? "never" : "on-request")","approvalsReviewer":"user","sandbox":{"type":"\#(open ? "dangerFullAccess" : "workspaceWrite")"}}}';;
                *'"method":"turn'*) echo '{"id":'$id',"result":{"turn":{"id":"t1"}}}'
                  echo '{"id":91,"method":"item/tool/call","params":{"threadId":"c1","turnId":"t1","callId":"y","tool":"browser_click","arguments":{"element":1}}}';;
                *'"id":91'*) echo '{"id":92,"method":"item/tool/call","params":{"threadId":"c1","turnId":"t1","callId":"z","tool":"browser_screenshot","arguments":{}}}';;
              esac
            done
            """#)
            try? FileManager.default.removeItem(at: log)
            var used: [AgentBrowser.Action] = []
            let chat = CodexChat(agent: AgentID(rawValue: "codex"), directory: folder.path, model: "m", effort: "high",
                                 permission: level, prompt: "go", tab: UUID())
            chat.onBrowser = {
                used.append($0)
                return $0 == .screenshot
                    ? .init(content: [["type": "image", "data": "eA==", "mimeType": "image/png"]]) : .text("clicked it")
            }
            chat.browserElement = { $0 == 1 ? #"button "Send""# : nil }
            if !open {
                wait { chat.approvals.count == 1 }
                let card = chat.approvals[0]
                precondition(card.title == "Allow Codex to click on the page in its browser tab?" && used.isEmpty)
                precondition(card.blocks.map(\.text) == [#"button "Send""#] && card.suggestions.isEmpty)
                chat.deny(card)
                wait { chat.approvals.count == 1 } // The picture.
                precondition(used.isEmpty && logged().contains(AgentBrowser.declined))
                chat.allow(chat.approvals[0], always: false, answers: nil)
            }
            wait { logged().contains(#"data:image\/png;base64,eA=="#) }
            precondition(used == (open ? [.click(1), .screenshot] : [.screenshot]) && chat.approvals.isEmpty)
            precondition(logged().contains(#""name":"browser_type""#))
            chat.stop()
        }
    }
}
