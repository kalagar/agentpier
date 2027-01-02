import AppKit
import SwiftUI

/// The parts of the self-check for edits, commands, reads and the time taken.
/// The shapes are recorded from Claude Code 2.1.358 and codex-cli 0.180.0, except
/// two of Codex: a refused edit follows its schema, and a stopped command the exit
/// codes in saved threads.
extension SessionHistory {
    private static let place = "/x/shop"

    /// What each row of a chat shows.
    private static func shown(_ items: [ChatItem]) -> [String] {
        ChatRow.rows(items).flatMap { row -> [String] in
            let item = row.items[0]
            if !row.looks.isEmpty { return [Look.summary(Look.distinct(row.looks, in: place)) + (row.running ? " (running)" : "")] }
            switch item.activity {
            case .edits(let edits): return edits.map { "\(name($0)) \(item.state) \(counts($0.diff))" }
            case .command(let command): return ["\(command) \(item.state) \(item.output ?? "nil")"]
            case .looks(let looks): return ["\(looks.map(\.name)) \(item.state) \(item.output ?? "nil")"]
            case nil: return [item.kind == .tool ? "\(item.toolName) \(item.state)" : item.text]
            }
        }
    }

    private static func name(_ edit: FileEdit) -> String {
        (edit.deleted ? "delete " : "") + edit.path.path(in: place) + (edit.movedTo.map { " → " + $0.path(in: place) } ?? "")
    }
    private static func counts(_ diff: FileDiff?) -> String { diff.map { "+\($0.added) -\($0.removed)" } ?? "no diff" }

    private static func numbers(_ diff: FileDiff?) -> [String] {
        (diff?.lines ?? []).map { line in
            switch line.kind {
            case .same: "\(line.number) \(line.text)"
            case .added: "\(line.number)+\(line.text)"
            case .removed: "\(line.number)-\(line.text)"
            case .gap: "gap"
            }
        }
    }

    private static func diff(_ item: ChatItem?, _ index: Int = 0) -> FileDiff? {
        guard case .edits(let edits) = item?.activity else { return nil }
        return edits[index].diff
    }

    // MARK: Messages

    private static func call(_ id: String, _ tool: String, _ input: [String: Any]) -> [String: Any] {
        ["type": "assistant", "message": ["content": [["type": "tool_use", "id": id, "name": tool, "input": input]]]]
    }
    private static func answer(_ text: String) -> [String: Any] { ["type": "assistant", "message": ["content": [["type": "text", "text": text]]]] }
    /// As in the stream; see `saved`.
    private static func result(_ id: String, _ text: String, _ details: Any? = nil, error: Bool = false, end: String? = nil) -> [String: Any] {
        var message: [String: Any] = ["type": "user", "message": ["content": [["type": "tool_result", "tool_use_id": id, "content": text, "is_error": error]]]]
        message["tool_use_result"] = details
        if let end { message["tool_result_meta"] = [["id": id, "non_execution_kind": "user-rejected", "call_ended": end]] }
        return message
    }
    private static func claude(_ messages: [[String: Any]]) -> [ChatItem] {
        let lines = messages.filter { $0["type"] as? String != "result" }.map { message -> Data in
            var message = message
            message["toolUseResult"] = message.removeValue(forKey: "tool_use_result")
            if let meta = message.removeValue(forKey: "tool_result_meta") as? [[String: Any]] { message["toolCallEnded"] = meta[0]["call_ended"] }
            return try! JSONSerialization.data(withJSONObject: message)
        }
        var items = parseClaude(Data(lines.joined(separator: [0x0A]))).items
        items.stopTools() // As `load` does.
        return items
    }

    private static func ran(_ command: String, _ status: String = "completed", code: Int? = 0, output: String = "") -> [String: Any] {
        ["type": "commandExecution", "id": UUID().uuidString, "command": command, "cwd": place, "status": status, "exitCode": code ?? NSNull(),
         "aggregatedOutput": output, "commandActions": [["type": "unknown", "command": command]]]
    }
    private static func changed(_ status: String = "completed", _ changes: [String: Any]...) -> [String: Any] {
        ["type": "fileChange", "id": UUID().uuidString, "status": status, "changes": changes]
    }
    private static func change(_ path: String, _ type: String, _ diff: String?, to target: String? = nil) -> [String: Any] {
        var change: [String: Any] = ["path": "\(place)/\(path)", "kind": ["type": type, "move_path": target.map { "\(place)/\($0)" } ?? NSNull()]]
        change["diff"] = diff
        return change
    }
    private static func codex(_ items: [[String: Any]], turn status: String = "completed") -> [ChatItem] {
        var items = parseCodex(["turns": [["status": status, "items": items]]]).items
        items.stopTools()
        return items
    }

    // MARK: Checks

    static func checkTools() {
        func tool(_ activity: ToolActivity, _ state: ToolState) -> ChatItem { ChatItem(kind: .tool, text: "", state: state, activity: activity) }
        let read = tool(.looks([Look(kind: .read, name: "\(place)/a.swift")]), .done)
        precondition([read, tool(.command("ls"), .done)].workingFiles(in: place) == ["a.swift"])
        precondition([read, tool(.edits([FileEdit(path: "\(place)/b.md")]), .running)].workingFiles(in: place) == ["b.md"])
        precondition([read, tool(.command("ls"), .running)].workingFiles(in: place).isEmpty)
        checkDiffs()
        checkStates()
        checkCommands()
        checkLooks()
    }

    private static func checkDiffs() {
        // Codex: one change with several files, each with its own card.
        let patch = "@@ -9,3 +9,4 @@\n nine\n-ten\n+plum\n+pear\n eleven\n@@ -79,3 +80,3 @@\n a\n-b\n+c\n d\n"
        let target = "\(place)/new.txt"
        let several = codex([changed("completed", change("five.txt", "add", "1\n2\n3\n4\n5\n"), change("gone.txt", "delete", "a\nb\nc\nd\n"),
                                     change("src/hundred.txt", "update", patch), change("old.txt", "update", "\n\nMoved to: \(target)", to: "new.txt"),
                                     change("a.txt", "update", patch + "\n\nMoved to: \(target)", to: "new.txt"))])
        precondition(shown(several) == ["five.txt done +5 -0", "delete gone.txt done +0 -4", "src/hundred.txt done +3 -2", "old.txt → new.txt done no diff",
                                        "a.txt → new.txt done +3 -2"], "\(shown(several))")
        precondition(numbers(diff(several[0])) == ["1+1", "2+2", "3+3", "4+4", "5+5"])
        precondition(numbers(diff(several[0], 1)) == ["1-a", "2-b", "3-c", "4-d"])
        // Two places, and the numbers after an added line.
        let places = ["9 nine", "10-ten", "10+plum", "11+pear", "12 eleven", "gap", "80 a", "80-b", "81+c", "82 d"]
        precondition([2, 4].allSatisfy { numbers(diff(several[0], $0)) == places }, "\(numbers(diff(several[0], 2)))")

        // Claude: the same places, then a new file with and without a last line break.
        let file = ["file_path": "\(place)/src/hundred.txt"]
        func edited(_ details: Any?, error: Bool = false) -> [ChatItem] { claude([call("e", "Edit", file), result("e", "text", details, error: error)]) }
        let hunks: [[String: Any]] = [["oldStart": 9, "newStart": 9, "lines": [" nine", "-ten", "+plum", "+pear", " eleven"]],
                                      ["oldStart": 79, "newStart": 80, "lines": [" a", "-b", "+c", " d", "\\ No newline at end of file"]]]
        let two = edited(["filePath": file["file_path"]!, "structuredPatch": hunks])
        precondition(shown(two) == ["src/hundred.txt done +3 -2"] && numbers(diff(two[0])) == places)
        for content in ["1\n2\n3\n4\n5\n", "1\r\n2\r\n3\r\n4\r\n5"] {
            let created = edited(["type": "create", "content": content, "structuredPatch": [Any]()])
            precondition(numbers(diff(created[0])) == ["1+1", "2+2", "3+3", "4+4", "5+5"])
        }

        // Failed or refused: no numbers. No diff, or one that cannot be read: the path alone.
        precondition(shown(edited("Error: The user denied this action.", error: true)) == ["src/hundred.txt failed no diff"])
        for status in ["failed", "declined"] {
            precondition(shown(codex([changed(status, change("a", "update", patch))])) == ["a failed no diff"])
        }
        for details: Any? in [nil, "text", ["structuredPatch": [["lines": ["+a"]]]], ["structuredPatch": [["oldStart": 1, "newStart": 1, "lines": ["?a"]]]],
                              ["structuredPatch": [Any]()], ["type": "create", "content": ""]] as [Any?] {
            precondition(shown(edited(details)) == ["src/hundred.txt done no diff"])
        }
        for text in [nil, "", "what", "@@ -1,3 +1,3 @@\n a\n-b\n"] {
            precondition(shown(codex([changed("completed", change("a", "update", text))])) == ["a done no diff"])
        }

        // 20 lines and 21. A gap is not a line.
        func long(_ count: Int) -> FileDiff { FileDiff(content: String(repeating: "x\n", count: count), .added)! }
        precondition(long(20).hidden == 0 && long(20).cut == 20 && long(21).hidden == 1 && long(21).cut == 20)
        let spread = FileDiff(hunks: [(1, 1, Array(repeating: "+a", count: 19)), (40, 59, ["+b", "+c"])])!
        precondition(spread.hidden == 1 && spread.cut == 21 && spread.lines[19].kind == .gap)
        let after = FileDiff(hunks: [(1, 1, Array(repeating: "+a", count: 20)), (40, 60, ["+b"])])!
        precondition(after.cut == 20 && after.hidden == 1)

        precondition("/private/tmp/x/a".path(in: "/tmp/x") == "a" && "/x/shopping/a".path(in: "/x/shop") == "/x/shopping/a" && "src/../a".path(in: place) == "a")
    }

    private static func checkStates() {
        let run: [String: Any] = ["command": "sleep 60"]
        precondition(shown(claude([call("a", "Bash", run)])) == ["sleep 60 stopped nil"])
        precondition(shown(claude([call("a", "Bash", run), result("a", "ready", ["stdout": "ready", "interrupted": false])])) == ["sleep 60 done ready"])
        precondition(shown(claude([call("a", "Bash", run), result("a", "Exit code 3\nno", "Error", error: true)])) == ["sleep 60 failed Exit code 3\nno"])
        // Refused by the user, and stopped: Claude reports both as errors.
        precondition(shown(claude([call("a", "Bash", run), result("a", "The user denied this action.", "Error", error: true)]))
                     == ["sleep 60 failed The user denied this action."])
        for end in ["stopped_during_run", "stopped_before_run", "end_unknown"] {
            precondition(shown(claude([call("a", "Bash", run), result("a", "Do not go on.", "User rejected tool use", error: true, end: end)])) == ["sleep 60 stopped nil"])
        }
        let shell = "mcp__lean-ctx__ctx_shell"
        precondition(shown(claude([call("a", shell, run), result("a", "x\n---EXIT:3\n")])) == ["sleep 60 failed x\n---EXIT:3\n"])
        precondition(shown(claude([call("a", shell, run), result("a", "---EXIT:1\nx\n---EXIT:0")])) == ["sleep 60 done ---EXIT:1\nx\n---EXIT:0"])

        // Codex runs everything in a shell.
        precondition(shown(codex([ran("/bin/zsh -lc 'seq 1 500; exit 3'", "failed", code: 3, output: "500\n")])) == ["seq 1 500; exit 3 failed 500\n"])
        precondition(shown(codex([ran("make", "declined", code: nil)])) == ["make failed "])
        precondition(shown(codex([ran("make", "inProgress", code: nil)])) == ["make stopped nil"])
        precondition(shown(codex([ran("make", "failed", code: -1)], turn: "interrupted")) == ["make stopped "])
        precondition(shown(codex([ran("make", "failed", code: -1), ran("make", "failed", code: 1)])) == ["make failed ", "make failed "])
        // Cards of other tools stay as they are.
        precondition(claude([call("a", "WebSearch", ["query": "x"]), call("b", "mcp__lean-ctx__ctx_edit", ["path": "a"])]).allSatisfy { $0.activity == nil })

        let output = (1...500).map { "\($0)\n" }.joined(), tail = ToolActivity.tail(output)
        precondition(tail.text.hasPrefix("481\n") && tail.text.hasSuffix("\n500") && tail.earlier == 480)
        precondition(ToolActivity.tail("a\nb\n") == ("a\nb", 0) && ToolActivity.tail("") == ("", 0))
        let twenty = ToolActivity.tail((1...20).map { "\($0)\n" }.joined())
        precondition(twenty.earlier == 0 && twenty.text.hasPrefix("1\n"))

        precondition([800, 59_600, 72_000, 3_725_000].map(ChatItem.duration(milliseconds:)) == ["1s", "1m 0s", "1m 12s", "1h 2m"])
    }

    private static func checkCommands() {
        func looks(_ command: String) -> String? { Shell.looks(command).map { $0.map { "\($0.kind) \($0.name)" }.joined(separator: ", ") } }
        for (command, expected) in [
            ("cat a", "read a"), ("cat -n 'a b' c", "read a b, read c"), ("head -n 5 a", "read a"), ("tail -20 a", "read a"), ("cat a | head -5", "read a"),
            ("sed -n '39,41p;79,81p' a", "read a"), ("sed -n 1,\\$p a", "read a"), ("cat a; cat b && ls\ncat c", "read a, read b, listed ., read c"),
            ("ls -la src test", "listed src, listed test"), ("rg -n plum", "searched plum"), ("grep -rnA 3 \"a|b$\" src | head", "searched a|b$"),
            ("rg -tswift -g '*.md' -e a -e b .", "searched a, searched b"), ("rg --files src", "listed src"), ("rg --files-with-matches a", "searched a"),
            ("find src -name '*.txt' -type f", "searched *.txt"), ("find src test -type f", "listed src, listed test"),
            ("lean-ctx read a -m full", "read a"), ("lean-ctx -c 'cat a'", "read a"), ("/opt/bin/lean-ctx -c \"rg \\\"x y\\\"\"", "searched x y"),
            ("lean-ctx -c 'cat a b'; lean-ctx -c 'ls'; cat c", "read a, read b, listed ., read c"), ("lean-ctx grep plum src", "searched plum"),
        ] { precondition(looks(command) == expected, "\(command): \(looks(command) ?? "nil")") }
        for command in [
            "", "cat", "cat a && rm a", "cat a > b", "cat a 2>/dev/null", "cat <a", "cat $(rm a)", "cat `rm a`", "cat \"$(rm a)\"", "cat $FILE", "cat a & rm a", "(cat a)",
            "cat *.txt", "cat {a,b}", "cat 'a", "X=1 cat a", "sudo cat a", "swift build", "sed -i s/a/b/ a", "sed -n 'w b' a", "sed -n 1p -i a", "sed -n '1e rm a' b",
            "find . -delete", "find . -exec rm {} +", "find . -name a -fprint b", "rg --pre ./x a", "rg --pre=./x a", "grep -nf a b", "| cat a", "cat a |", "cat a | tee b",
            "lean-ctx -c 'swift build'", "lean-ctx -c 'cat a > b'", "lean-ctx gain", "lean-ctx -c cat a", "cat a # b",
        ] { precondition(looks(command) == nil, "\(command): \(looks(command) ?? "nil")") }
        precondition(Shell.unwrapped("/bin/zsh -lc \"lean-ctx -c 'ls'\"") == "lean-ctx -c 'ls'" && Shell.unwrapped("zsh a b") == "zsh a b")
    }

    private static func checkLooks() {
        // Three reads and two searches, with each agent's own tools and through lean-ctx.
        func done(_ calls: (String, [String: Any])...) -> [[String: Any]] {
            calls.enumerated().flatMap { [call("\($0)", $1.0, $1.1), result("\($0)", "ok")] }
        }
        func file(_ name: String) -> [String: Any] { ["file_path": "\(place)/\(name)"] }
        let both = ["Read 3 files, searched 2 patterns"]
        precondition(shown(claude(done(("Read", file("a")), ("Read", file("b")), ("Grep", ["pattern": "x"]), ("Read", file("c")), ("Glob", ["pattern": "*.y"])))) == both)
        let lean = "mcp__lean-ctx__"
        precondition(shown(claude(done((lean + "ctx_read", ["path": "\(place)/a"]), ("Bash", ["command": "lean-ctx read b"]), ("Bash", ["command": "lean-ctx -c 'cat c'"]),
                                       (lean + "ctx_search", ["pattern": "x"]), ("Bash", ["command": "rg y"])))) == both)
        precondition(shown(codex([ran("/bin/zsh -lc 'cat a b'"), ran("lean-ctx -c 'cat \(place)/c; rg x'"), ran("rg y")])) == both)
        precondition(shown(codex([["type": "mcpToolCall", "id": "m", "server": "lean-ctx", "tool": "ctx_read", "status": "completed", "arguments": ["path": "a"]]])) == ["Read 1 file"])
        precondition(shown(codex([ran("cat a b c"), ran("ls src test")])) == ["Read 3 files, listed 2 folders"])

        // In order, one row for each run of reads.
        let order = shown(claude(done(("Read", file("a")), ("Read", file("b")), ("Bash", ["command": "make"]), ("Read", file("a"))) + [answer("Hm")]
                                 + [call("z", "Read", file("a")), result("z", "ok")]))
        precondition(order == ["Read 2 files", "make done ok", "Read 1 file", "Hm", "Read 1 file"], "\(order)")
        precondition(shown(codex([ran("cat a"), ran("cat ./a"), ran("cat \(place)/a")])) == ["Read 1 file"])
        // A failed read stands alone, with its error.
        let failed = [call("a", "Read", file("a")), result("a", "ok"), call("b", "Read", file("no")), result("b", "<tool_use_error>No file.</tool_use_error>", error: true),
                      call("c", "Read", file("c")), result("c", "ok")]
        precondition(shown(claude(failed)) == ["Read 1 file", "[\"\(place)/no\"] failed No file.", "Read 1 file"])
        precondition(shown(codex([ran("cat a"), ran("cat no", "failed", code: 1, output: "No file."), ran("cat b")]))
                     == ["Read 1 file", "[\"\(place)/no\"] failed No file.", "Read 1 file"])

        // A search without a match is no failure, but one with an error is.
        precondition(shown(codex([ran("cat a"), ran("rg nothing", "failed", code: 1), ran("cat b")])) == ["Read 2 files, searched 1 pattern"])
        for (status, code, output) in [("failed", 2, ""), ("failed", 1, "No such file."), ("declined", 1, "")] {
            precondition(shown(codex([ran("rg x", status, code: code, output: output)])) == ["[\"x\"] failed \(output)"])
        }
        precondition(shown(codex([ran("rg x; cat no", "failed", code: 1)])) == ["[\"x\", \"\(place)/no\"] failed "])

        // The row keeps its identity while it grows.
        var items = [ChatItem(kind: .tool, text: "", state: .done, activity: .looks([Look(kind: .read, name: "a")]))]
        let id = ChatRow.rows(items)[0].id
        items.append(ChatItem(kind: .tool, text: "", activity: .looks([Look(kind: .listed, name: "b")])))
        precondition(ChatRow.rows(items).map(\.id) == [id] && shown(items) == ["Read 1 file, listed 1 folder (running)"])

        // The time stands above a message that waits, but not above an answered one.
        items = [ChatItem(kind: .user, text: "1"), ChatItem(kind: .assistant, text: "A"), ChatItem(kind: .user, text: "2")]
        items.addTime(milliseconds: 1000)
        items.addTime(milliseconds: 2000)
        items.addTime(milliseconds: nil)
        precondition(items.map(\.text) == ["1", "A", "Finished in 1s", "2", "Finished in 2s"])
    }

    /// The same turn live and saved, for each agent, from its process to the rows.
    @MainActor
    static func checkToolTurns(in folder: URL, stub: (_ agent: String, _ script: String) -> Void, wait: (() -> Bool) -> Void) {
        let feed = folder.appendingPathComponent("feed.jsonl")
        func play(_ messages: [[String: Any]]) {
            try! Data(messages.map { try! JSONSerialization.data(withJSONObject: $0) }.joined(separator: [0x0A]) + [0x0A]).write(to: feed)
        }
        let path = ["file_path": "\(place)/a.swift"]
        let hunk: [String: Any] = ["oldStart": 1, "newStart": 1, "lines": ["-a", "+b", "+c"]]
        let turn = [call("1", "Edit", path), result("1", "ok", ["structuredPatch": [hunk]]), call("2", "Edit", path), result("2", "no", "Error", error: true),
                    call("3", "Bash", ["command": "make"]), result("3", "Exit code 1", "Error", error: true), call("4", "Read", path), result("4", "ok"),
                    call("5", "Grep", ["pattern": "x"]), result("5", "ok"), answer("Done"), call("6", "Bash", ["command": "sleep 60"])]
        let stopped = result("6", "Stop.", "User rejected tool use", error: true, end: "stopped_during_run")
        let rows = ["a.swift done +2 -1", "a.swift failed no diff", "make failed Exit code 1", "Read 1 file, searched 1 pattern", "Done"]
        for (last, state, time) in [(result("6", "ok"), "done ok", true), (stopped, "stopped nil", false), (nil, "stopped nil", false)] {
            let messages = turn + [last].compactMap { $0 }
            play([["type": "system", "subtype": "init", "session_id": "s"]] + messages + [["type": "result", "is_error": !time, "duration_ms": 72_000, "result": "end"]])
            stub("claude", "cat '\(feed.path)'; cat > /dev/null")
            let chat = try! ClaudeChat(agent: AgentID(rawValue: "claude-personal"), directory: folder.path, arguments: [], prompt: "go", tab: UUID())
            wait { !chat.busy }
            let live = shown(chat.items), expected = rows + ["sleep 60 \(state)"]
            precondition(live == ["go"] + expected + [time ? "Finished in 1m 12s" : "end"], "\(live)")
            precondition(shown(claude(messages)) == expected)
            chat.stop()
            wait { chat.ended }
        }

        let patch = "@@ -1 +1,2 @@\n-a\n+b\n+c\n"
        let items = [changed("completed", change("a.swift", "update", patch)), changed("declined", change("a.swift", "update", patch)),
                     ran("/bin/zsh -lc 'make'", "failed", code: 1, output: "Exit code 1"), ran("cat a.swift"), ran("rg x"), ["type": "agentMessage", "id": "m", "text": "Done"]]
        for (last, status, state) in [(ran("sleep 60", output: "ok"), "completed", "done ok"), (ran("sleep 60", "inProgress", code: nil), "interrupted", "stopped nil")] {
            func tell(_ method: String, _ more: [String: Any]) -> [String: Any] { ["method": method, "params": more.merging(["threadId": "c1"]) { $1 }] }
            let steps = (items + [last]).flatMap { item -> [[String: Any]] in
                var begun = item
                begun["status"] = "inProgress"
                begun["exitCode"] = nil
                return [tell("item/started", ["item": begun])] + (item["status"] as? String == "inProgress" ? [] : [tell("item/completed", ["item": item])])
            }
            play([tell("turn/started", ["turn": ["id": "t1"]])] + steps + [tell("turn/completed", ["turn": ["id": "t1", "status": status, "durationMs": 3_725_000]])])
            stub("codex", #"""
            read -r line; echo '{"id":1,"result":{}}'; read -r line; read -r line
            echo '{"id":2,"result":{"thread":{"id":"c1"},"approvalPolicy":"on-request","approvalsReviewer":"user","sandbox":{"type":"workspaceWrite"}}}'
            read -r line; echo '{"id":3,"result":{"turn":{"id":"t1"}}}'; cat '\#(feed.path)'; cat > /dev/null
            """#)
            let chat = CodexChat(agent: AgentID(rawValue: "codex"), directory: folder.path, model: nil, effort: nil, prompt: "go", tab: UUID())
            wait { !chat.busy }
            // Without the message, which Codex would first have to confirm.
            let live = shown(chat.items.filter { $0.kind != .user }), expected = rows + ["sleep 60 \(state)"]
            precondition(live == expected + (status == "completed" ? ["Finished in 1h 2m"] : []), "\(live)")
            precondition(shown(codex(items + [last], turn: status)) == expected)
            chat.stop()
        }
    }

    /// Clicks on the cards. The long diff stays fast because only its visible lines are drawn.
    @MainActor
    static func checkToolViews() {
        final class Shown: ObservableObject { @Published var items: [ChatItem] = []; @Published var typed = "" }
        struct Host: View {
            @ObservedObject var shown: Shown
            var body: some View {
                VStack(spacing: 0) {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(ChatRow.rows(shown.items)) { ActivityView(row: $0, folder: SessionHistory.place) }
                        }
                    }
                    Text(shown.typed).frame(height: 20)
                }
                .frame(width: 640, height: 800)
                .background(Theme.Palette.windowBackground)
            }
        }
        let shown = Shown(), host = NSHostingView(rootView: Host(shown: shown))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 800), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        // Out of sight; a window that was never ordered in takes no clicks.
        window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
        window.orderFrontRegardless()
        defer { window.close() }
        func settle() {
            for _ in 0..<4 {
                RunLoop.main.run(until: .now.addingTimeInterval(0.01))
                host.layoutSubtreeIfNeeded()
                host.displayIfNeeded()
            }
        }
        /// From the top left.
        func click(_ x: CGFloat, _ y: CGFloat) {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                window.sendEvent(NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: 800 - y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
                settle()
            }
            settle()
        }
        func scroll(_ view: NSView? = nil) -> NSScrollView? {
            let view = view ?? host
            return view as? NSScrollView ?? view.subviews.lazy.compactMap { scroll($0) }.first
        }
        func height() -> CGFloat { scroll()!.documentView!.frame.height }
        let output = (1...500).map { "\($0)\n" }.joined()
        let script = (1...30).map { "echo \($0)" }.joined(separator: "\n")
        for (item, y) in [(codex([ran(script, output: "ready")])[0], 20), (codex([ran("cat a b; rg x")])[0], 15),
                          (codex([ran("make", "failed", code: 3, output: output)])[0], 20)] as [(ChatItem, CGFloat)] {
            shown.items = [item]
            settle()
            let closed = height()
            click(100, y)
            precondition(height() > closed + 40)
            click(100, y)
            precondition(height() == closed)
        }

        // A failed command without output has no empty box.
        let heights = [ran("make"), ran("make", "failed", code: 1)].map { command -> CGFloat in
            shown.items = codex([command])
            settle()
            return height()
        }
        precondition(heights[0] > 0 && heights[0] == heights[1], "\(heights)")

        // The control below a long diff.
        shown.items = codex([changed("completed", change("big.swift", "add", (1...5000).map { "let value\($0) = \"text\"\n" }.joined()))])
        settle()
        let closed = height()
        precondition(closed > 400 && closed < 500)
        click(100, closed - 14)
        precondition(height() > 90_000)
        let start = Date()
        for letter in "What does it do?" {
            shown.typed.append(letter)
            RunLoop.main.run(until: .now)
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
        }
        // Takes about 10 ms.
        precondition(Date().timeIntervalSince(start) < 1)
    }
}
