import Foundation

extension SessionHistory {
    /// Permission modes, from the account's settings to Claude and back.
    @MainActor
    static func checkPermissions(in folder: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void) {
        let settings = folder.appendingPathComponent("settings.json")
        func setting(_ json: String) -> PermissionMode {
            try! Data(json.utf8).write(to: settings)
            return PermissionMode.setting(in: settings)
        }
        precondition(PermissionMode.setting(in: folder.appendingPathComponent("none.json")) == .manual)
        precondition(setting("{}") == .manual && setting("not json") == .manual)
        precondition(setting(#"{"permissions":{"defaultMode":"plan"}}"#) == .plan)
        precondition(setting(#"{"permissions":{"defaultMode":"bypassPermissions"}}"#) == .bypass)
        // The CLI's other name for its default, and names that it does not know.
        precondition(setting(#"{"permissions":{"defaultMode":"manual"}}"#) == .manual)
        precondition(setting(#"{"permissions":{"defaultMode":"unknown"}}"#) == .manual)
        precondition(setting(#"{"permissions":{"defaultMode":7}}"#) == .manual)
        // A level of Codex is no mode of Claude.
        precondition(setting(#"{"permissions":{"defaultMode":"readOnly"}}"#) == .manual && PermissionMode(reported: "custom") == .unknown)

        // Speaks as Claude Code 2.1.358 does. It refuses Auto, and a message
        // makes it report the mode that the message names.
        let log = folder.appendingPathComponent("permission-log").path
        stub(#"""
        echo "$*" >> '\#(log)'
        while read -r line; do
          id=$(printf '%s' "$line" | sed 's/.*"request_id":"\([^"]*\)".*/\1/')
          mode=$(printf '%s' "$line" | sed 's/.*"mode":"\([^"]*\)".*/\1/')
          case "$line" in
            *set_permission_mode*)
              echo "set $mode" >> '\#(log)'
              if [ "$mode" = auto ]; then
                echo '{"type":"control_response","response":{"subtype":"error","request_id":"'$id'","error":"No auto here"}}'
                echo '{"type":"stream_event","event":{"type":"content_block_delta","delta":{"type":"text_delta","text":" end"}}}'
              else
                echo '{"type":"control_response","response":{"subtype":"success","request_id":"'$id'","response":{"mode":"'$mode'"}}}'
              fi;;
            *write-slowly*)
              echo '{"type":"stream_event","event":{"type":"message_start","message":{"id":"m"}}}'
              echo '{"type":"stream_event","event":{"type":"content_block_start","content_block":{"type":"text"}}}'
              echo '{"type":"stream_event","event":{"type":"content_block_delta","delta":{"type":"text_delta","text":"begin"}}}';;
            *report-*)
              mode=$(printf '%s' "$line" | sed 's/.*report-\([A-Za-z]*\).*/\1/')
              echo '{"type":"system","subtype":"init","session_id":"s"}'
              echo '{"type":"system","subtype":"status","permissionMode":"'$mode'"}'
              echo '{"type":"assistant","message":{"content":[{"type":"text","text":"seen '$mode'"}]}}'
              echo '{"type":"result"}';;
          esac
        done
        """#)
        func logged() -> [String] { ((try? String(contentsOfFile: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init) }
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let agent = AgentID(rawValue: "claude-personal"), days = DaysLog.fileURL
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        defer { DaysLog.fileURL = days }
        func claude(_ mode: PermissionMode, _ draft: Draft) -> ClaudeChat {
            try! ClaudeChat(agent: agent, directory: folder.path, arguments: [], permission: mode, prompt: draft, tab: UUID())
        }

        // Starts in the chosen mode, and can go to Bypass permissions later.
        let chat = claude(.plan, "report-plan"), other = claude(.manual, "report-default")
        wait { !chat.busy && !other.busy && logged().count == 2 }
        precondition(logged().contains { $0.contains("--permission-mode plan --allow-dangerously-skip-permissions") })
        precondition(logged().contains { $0.contains("--permission-mode default --allow-dangerously-skip-permissions") })
        precondition(!logged().contains { $0.contains(" --dangerously-skip-permissions") })
        precondition(chat.permission == .plan)
        chat.setPermission(.bypass)
        precondition(chat.permission == .plan) // Not before Claude has confirmed it.
        wait { chat.permission == .bypass }
        precondition(other.permission == .manual && !chat.ended)

        // Refused while Claude writes: the mode in force stays, with the reason in the chat, and no text is lost.
        _ = chat.send("write-slowly")
        wait { chat.items.contains { $0.text == "begin" } }
        chat.setPermission(.auto)
        wait { chat.items.contains { $0.kind == .notice && $0.text.contains("No auto here") } }
        precondition(chat.permission == .bypass)
        wait { chat.items.contains { $0.text == "begin end" } }

        // Claude changes it, also to a mode that is not known here.
        _ = chat.send("report-acceptEdits")
        wait { chat.items.contains { $0.text == "seen acceptEdits" } }
        precondition(chat.permission == .acceptEdits)
        _ = chat.send("report-later")
        wait { chat.items.contains { $0.text == "seen later" } }
        precondition(chat.permission == .unknown)
        chat.stop(); other.stop()
        wait { chat.ended && other.ended }

        // A restored chat: a pick before the first message starts nothing, and counts for the start.
        weak var weakTab: DeferredChat?
        let tab = DeferredChat(restoring: "c1", agent: agent, project: project, permission: .manual) { claude(weakTab!.permission!, $0) }
        weakTab = tab
        tab.restored(Loaded())
        precondition(tab.permission == .manual)
        tab.setPermission(.acceptEdits)
        precondition(tab.permission == .acceptEdits && !tab.started)
        precondition(tab.send("report-acceptEdits"))
        wait { !tab.busy }
        precondition(logged().last!.contains("--permission-mode acceptEdits"))
        tab.stop()
        wait { tab.ended }
    }
}
