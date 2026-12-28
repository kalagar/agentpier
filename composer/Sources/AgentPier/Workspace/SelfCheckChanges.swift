import AppKit
import SwiftUI

/// The changes tab. The shapes are recorded from Claude Code 2.1.358 and
/// codex-cli 0.180.0, each with one subagent.
extension SessionHistory {
    private static let shop = "/x/shop"

    /// "A src/a.swift +2 -0", then "|" and the lines of each edit.
    private static func shown(_ edits: [AgentEdit]?, lines: Bool = false) -> [String]? {
        edits.map { ChangedFile.list($0, in: shop) }?.map { file in
            let name = "\(file.kind.rawValue) \(file.oldPath.map { "\($0) → " } ?? "")\(file.path)"
            guard !file.diffs.isEmpty else { return name }
            guard lines else { return "\(name) +\(file.added) -\(file.removed) in \(file.diffs.count)" }
            return name + file.diffs.map { diff in
                " | " + diff.lines.map { line in
                    switch line.kind {
                    case .same: "\(line.number) \(line.text)"
                    case .added: "\(line.number)+\(line.text)"
                    case .removed: "\(line.number)-\(line.text)"
                    case .gap: "gap"
                    }
                }.joined(separator: ", ")
            }.joined()
        }
    }

    // MARK: Claude

    private static func call(_ id: String, _ tool: String, _ input: [String: Any]) -> [String: Any] {
        ["type": "assistant", "message": ["content": [["type": "tool_use", "id": id, "name": tool, "input": input]]]]
    }
    private static func result(_ id: String, _ text: String = "ok", _ details: Any? = nil, error: Bool = false) -> [String: Any] {
        var message: [String: Any] = ["type": "user", "message": ["content": [["type": "tool_result", "tool_use_id": id, "content": text, "is_error": error]]]]
        message["tool_use_result"] = details
        return message
    }
    private static func file(_ name: String, _ more: [String: Any] = [:]) -> [String: Any] {
        ["file_path": "\(shop)/\(name)"].merging(more) { $1 }
    }
    private static func patch(_ line: Int, _ lines: String...) -> [String: Any] {
        ["structuredPatch": [["oldStart": line, "newStart": line, "lines": lines]]]
    }
    private static func claude(_ messages: [[String: Any]], nested: Bool = false) -> [AgentEdit] {
        var log = EditLog()
        messages.forEach { log.add(claude: $0, nested: nested) }
        return log.edits
    }

    private static func checkClaudeEdits() {
        // Two edits of one file are one entry, before a file that came between them.
        let several = claude([call("1", "Edit", file("a")), result("1", "ok", patch(1, "-a", "+b")), call("2", "Write", file("new")),
                              result("2", "ok", ["type": "create", "content": "1\n2\n", "structuredPatch": [Any]()]),
                              call("3", "Edit", file("a")), result("3", "ok", patch(7, " x", "+c"))])
        precondition(shown(several, lines: true) == ["M a | 1-a, 1+b | 7 x, 8+c", "A new | 1+1, 2+2"], "\(shown(several, lines: true)!)")

        // Refused, failed, still running, and stopped edits; then reads and commands.
        var stopped = result("s", "Stop.", "User rejected tool use", error: true)
        stopped["tool_result_meta"] = [["id": "s", "call_ended": "stopped_before_run"]]
        for nested in [false, true] {
            precondition(claude([call("1", "Edit", file("a", ["old_string": "a", "new_string": "b"])), result("1", "The user denied this action.", "Error", error: true),
                                 call("2", "Write", file("b", ["content": "b"])), call("s", "Edit", file("c")), stopped,
                                 call("3", "Bash", ["command": "sed -i '' s/a/b/ a"]), result("3"), call("4", "Read", file("a")), result("4")], nested: nested).isEmpty)
        }
        // Without a diff, the path stands alone.
        precondition(shown(claude([call("1", "Edit", file("a", ["old_string": "a", "new_string": "b"])), result("1")])) == ["M a"])

        // A subagent's edits come without details, and its record can repeat a call.
        let edit = call("1", "Edit", file("b", ["old_string": "x\ny\nz\n", "new_string": "x\nY\nz\n", "replace_all": false]))
        let write = call("2", "Write", file("c", ["content": "c1\nc2"]))
        let updated = "The file /x/shop/b has been updated successfully.", created = "File created successfully at: /x/shop/c"
        let nested = claude([edit, result("1", updated), write, result("2", created), edit, write, result("1", updated), result("2", created),
                             call("3", "Write", file("d", ["content": "x"])), result("3", updated),
                             call("4", "MultiEdit", file("e", ["edits": [["old_string": "a", "new_string": "b"], ["old_string": "", "new_string": "c"]]])), result("4", updated),
                             call("5", "NotebookEdit", ["notebook_path": "\(shop)/f.ipynb", "new_source": "x"]), result("5", updated)], nested: true)
        precondition(shown(nested, lines: true) == ["M b | 0 x, 0-y, 0+Y, 0 z", "A c | 1+c1, 2+c2", "M d", "M e | 0-a, 0+b, gap, 0+c", "M f.ipynb"], "\(shown(nested, lines: true)!)")
    }

    /// From files as Claude Code writes them.
    private static func checkClaudeRecords() {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let id = UUID().uuidString.lowercased(), project = home.appendingPathComponent("projects/-x-shop")
        func write(_ messages: [(Int, [String: Any])], to path: String) {
            let url = project.appendingPathComponent(path)
            try! FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let lines = messages.map { second, message -> Data in
                var message = message
                message["timestamp"] = "2026-12-28T10:00:0\(second).000Z"
                message["toolUseResult"] = message.removeValue(forKey: "tool_use_result")
                return try! JSONSerialization.data(withJSONObject: message)
            }
            try! Data(lines.joined(separator: [0x0A])).write(to: url)
        }
        precondition(claudeEdits(id: id, home: home) == nil && claudeEdits(id: id, home: nil) == nil)
        write([(1, ["type": "user", "message": ["content": "Hi"]])], to: "\(id).jsonl")
        precondition(claudeEdits(id: id, home: home) == []) // No edits is not the same as unreadable.
        precondition(claudeEdits(id: "../\(id)", home: home) == nil)

        // More messages than the chat shows, and a subagent that worked in between.
        let talk = (0..<300).map { _ in (2, ["type": "assistant", "message": ["content": [["type": "text", "text": "Hm"]]]] as [String: Any]) }
        write([(1, call("1", "Edit", file("a"))), (1, result("1", "ok", patch(1, "+a")))] + talk
              + [(5, call("2", "Edit", file("b"))), (5, result("2", "ok", patch(1, "+b")))], to: "\(id).jsonl")
        write([(3, call("3", "Write", file("sub", ["content": "s"]))), (4, result("3", "File created successfully at: x"))], to: "\(id)/subagents/agent-1.jsonl")
        write([(3, call("4", "Write", file("deep", ["content": "s"]))), (3, result("4", "File created successfully at: x"))], to: "\(id)/subagents/workflows/w/agent-2.jsonl")
        write([(3, call("5", "Write", file("no", ["content": "s"]))), (3, result("5", "File created successfully at: x"))], to: "\(id)/subagents/other.jsonl")
        precondition(shown(claudeEdits(id: id, home: home)) == ["M a +1 -0 in 1", "A deep +1 -0 in 1", "A sub +1 -0 in 1", "M b +1 -0 in 1"])

        try! Data("damaged".utf8).write(to: project.appendingPathComponent("\(id).jsonl"))
        precondition(claudeEdits(id: id, home: home) == nil)
    }

    // MARK: Codex

    private static func changed(_ id: String, at time: Int, _ status: String = "completed", _ changes: (path: String, type: String, diff: String?, target: String?)...) -> [String: Any] {
        ["type": "fileChange", "id": id, "status": status, "completedAtMs": time, "changes": changes.map { change -> [String: Any] in
            ["path": "\(shop)/\(change.path)", "kind": ["type": change.type, "move_path": change.target.map { "\(shop)/\($0)" } ?? NSNull()], "diff": change.diff ?? NSNull()]
        }]
    }

    private static func checkCodexEdits() {
        let patch = "@@ -1,3 +1,3 @@\n x\n-y\n+Y\n z\n"
        func started(_ thread: String) -> [String: Any] { ["type": "subAgentActivity", "id": UUID().uuidString, "kind": "started", "agentThreadId": thread] }
        func thread(_ items: [String: Any]...) -> [String: Any] { ["turns": [["status": "completed", "items": items]]] }
        let threads = [
            "main": thread(changed("1", at: 1, "completed", ("a", "update", patch, nil), ("n", "add", "1\n", nil)), started("sub"), started("sub"), started("gone"),
                           changed("4", at: 4, "completed", ("a", "update", patch, nil)), changed("5", at: 5, "declined", ("no", "update", patch, nil)),
                           changed("6", at: 6, "inProgress", ("no", "add", "1\n", nil)), changed("7", at: 7, "completed", ("p", "update", nil, nil))),
            // It starts one of its own, and names the first one again.
            "sub": thread(changed("2", at: 2, "completed", ("s", "add", "1\n", nil)), ["type": "collabAgentToolCall", "id": "w", "receiverThreadIds": ["deep", "main"]]),
            "deep": thread(changed("3", at: 3, "completed", ("d", "delete", "1\n2\n", nil))),
        ]
        func read(_ id: String) throws -> [String: Any]? {
            guard let thread = threads[id] else { throw ProcessError.failed("thread not found: \(id)") }
            return thread
        }
        let edits = try! codexEdits(id: "main", read: read)
        precondition(shown(edits) == ["M a +2 -2 in 2", "A n +1 -0 in 1", "A s +1 -0 in 1", "D d +0 -2 in 1", "M p"], "\(shown(edits)!)")
        // Another failure than a missing subagent must not pass for the whole list.
        precondition((try? codexEdits(id: "main") { if $0 == "deep" { throw ProcessError.timedOut("codex") } else { return try read($0) } }) == nil)
        precondition((try? codexEdits(id: "gone", read: read)) == nil)
    }

    // MARK: The list

    private static func checkChangedFiles() {
        func made(_ path: String, _ change: (inout FileEdit) -> Void = { _ in }) -> AgentEdit {
            var edit = FileEdit(path: path, diff: FileDiff(content: "x", .added))
            change(&edit)
            return AgentEdit(id: UUID().uuidString, files: [edit])
        }
        func list(_ edits: AgentEdit...) -> [String] { shown(edits)! }
        // One entry for each way to write a path.
        precondition(list(made("a"), made("/x/shop/a"), made("/x/shop/b/../a"), made("/y/a")) == ["M a +3 -0 in 3", "M /y/a +1 -0 in 1"])
        // A new file stays new, unless it goes.
        precondition(list(made("a") { $0.created = true }, made("a")) == ["A a +2 -0 in 2"])
        precondition(list(made("a") { $0.created = true }, made("a") { $0.deleted = true }) == ["D a +2 -0 in 2"])
        precondition(list(made("a") { $0.deleted = true }, made("a") { $0.created = true }) == ["M a +2 -0 in 2"])
        // Renamed, further edited, renamed back, and over another file.
        precondition(list(made("a") { $0.movedTo = "b" }, made("b")) == ["M a → b +2 -0 in 2"])
        precondition(list(made("a") { $0.movedTo = "b" }, made("b") { $0.movedTo = "a" }) == ["M a +2 -0 in 2"])
        precondition(list(made("b"), made("a") { $0.movedTo = "b" }, made("c")) == ["M a → b +2 -0 in 2", "M c +1 -0 in 1"])
        // A new file over one that was there does not make that one new.
        precondition(list(made("b"), made("a") { $0.created = true; $0.movedTo = "b" }) == ["M b +2 -0 in 2"])
        precondition(list(made("b") { $0.created = true }, made("a") { $0.created = true; $0.movedTo = "b" }) == ["A b +2 -0 in 2"])
        // Its old name can be used again. The first entry keeps its id.
        let edits = [made("a") { $0.movedTo = "b" }, made("a") { $0.created = true }], files = ChangedFile.list(edits, in: shop)
        precondition(files.map(\.path) == ["b", "a"] && Set(files.map(\.id)).count == 2 && files[0].id == ChangedFile.list([edits[0]], in: shop)[0].id)
    }

    // MARK: Tabs

    @MainActor
    @Observable
    final class EditingFake: AgentChat {
        var items: [ChatItem] = []
        var edits: [AgentEdit] = []
        var approvals: [ApprovalRequest] = []
        var undelivered: [Draft] = []
        var turn = TurnState()
        var ended = false
        var sessionID: String? = "s"
        var answered = true
        var onResumeFailed: ((ResumeFailure) -> Void)?
        var onReturned: (([Draft], Bool) -> Void)?
        func send(_ draft: Draft) -> Bool { true }
        func interrupt() {}
        func stop() {}
        func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {}
        func deny(_ request: ApprovalRequest) {}
    }

    @MainActor
    private static func run(_ work: @escaping @MainActor () async -> Void) {
        var done = false
        Task { await work(); done = true }
        let end = Date().addingTimeInterval(10)
        while !done {
            precondition(Date() < end, "timed out")
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }
    }

    @MainActor
    static func checkChanges() {
        checkClaudeEdits()
        checkClaudeRecords()
        checkCodexEdits()
        checkChangedFiles()

        // A restored chat: its record can already hold edits that also came live.
        let project = Project(path: shop, lastOpened: nil, isFavorite: false), fake = EditingFake()
        func edit(_ id: String) -> AgentEdit { AgentEdit(id: id, files: [FileEdit(path: id)]) }
        let chat = DeferredChat(restoring: "s", agent: .fallback, project: project) { _ in fake }
        let session = Session(id: UUID(), agent: .fallback, project: project, preference: LaunchPreference(model: nil, effort: nil), chat: chat)
        func ids() -> [String] { chat.edits.map(\.id) }
        run { await session.readPastEdits { _, _ in nil } }
        guard case .failed = chat.pastEdits else { preconditionFailure() }
        fake.edits = [edit("2"), edit("3")]
        try! chat.start("go")
        precondition(ids() == ["2", "3"])
        run { await session.readPastEdits { id, _ in id == "s" ? [edit("1"), edit("2")] : nil } }
        precondition(ids() == ["1", "2", "3"])
        run { await session.readPastEdits { _, _ in preconditionFailure("read twice") } }
        // A new chat has nothing to read.
        let new = DeferredChat(project: project) { _ in fake }
        run { await new.readPastEdits { _ in preconditionFailure("read a new chat") } }
        guard case .none = new.pastEdits else { preconditionFailure() }
        precondition(new.edits.isEmpty)

        // Kept over a restart by its type, without the file that was selected.
        let tab = SideTab(.changes, in: project)
        tab.selectedFile = "secret.txt"
        precondition(tab.shell == nil && tab.works && tab.name == "Changes" && tab.spokenName == "Changes" && !SideTab(in: project).works)
        session.add(tab)
        let saved = try! JSONDecoder().decode(SavedTab.self, from: JSONEncoder().encode(session.saved))
        precondition(saved.side == [SavedSideTab(id: tab.id, type: "changes")])
        let back = WorkspaceController(store: SessionStore()).session(for: saved, in: project, text: "")
        precondition(back.sideTabs.map(\.kind) == [.changes] && back.sideTab?.id == tab.id)

        // ⌘W means it once its content has the keyboard. Showing the panel does not give it that.
        let panel = SidePanel()
        panel.toggle(beside: session)
        precondition(panel.shown && !panel.takesFocus(tab) && panel.keyboardTab(of: session) == nil)
        panel.focus(tab)
        precondition(panel.takesFocus(tab) && !panel.takesFocus(tab))
        panel.focusedContent = tab.id
        precondition(panel.keyboardTab(of: session) === tab)
        checkChangesView()
    }

    /// Clicks in the real view, and an edit that comes while a file is open.
    @MainActor
    private static func checkChangesView() {
        let project = Project(path: shop, lastOpened: nil, isFavorite: false), fake = EditingFake(), store = SessionStore(), panel = SidePanel()
        let chat = DeferredChat(project: project) { _ in fake }
        let session = Session(id: UUID(), agent: .fallback, project: project, preference: LaunchPreference(model: nil, effort: nil), chat: chat)
        let tab = SideTab(.changes, in: project)
        store.open(project)
        store.add(session)
        session.add(tab)
        let size = NSSize(width: 340, height: 700)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: SidePanelView(store: store, panel: panel, onOpen: { _ in }, onClose: { _, _ in }).frame(width: size.width, height: size.height))
        window.contentView = host
        window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
        window.orderFrontRegardless()
        defer { window.close() }
        func settle() { RunLoop.main.run(until: .now + 0.1); host.layoutSubtreeIfNeeded(); host.displayIfNeeded() }
        func click(_ x: CGFloat, _ y: CGFloat) {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                window.sendEvent(NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: size.height - y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
            }
            settle()
        }
        func scrolls(_ view: NSView) -> [NSScrollView] { (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap(scrolls) }
        /// The diff's, which is the lowest.
        func diff() -> NSScrollView { scrolls(host).min { $0.convert($0.bounds, to: nil).minY < $1.convert($1.bounds, to: nil).minY }! }
        func edit(_ name: String, lines: Int) -> AgentEdit {
            AgentEdit(id: UUID().uuidString, files: [FileEdit(path: name, created: true, diff: FileDiff(content: String(repeating: "x\n", count: lines), .added))])
        }
        settle()
        fake.edits = [edit("a", lines: 3), edit("b", lines: 5000)]
        try! chat.start("go")
        settle()
        precondition(tab.selectedFile == "a")
        let row = 40 + 39 + 8 + 15 as CGFloat // Tabs, summary and padding.
        click(150, row + 32)
        precondition(tab.selectedFile == "b" && diff().documentView!.frame.height > 80_000, "\(tab.selectedFile ?? "nil")")

        // A third file joins the list; the open one stays, where it was scrolled to.
        diff().contentView.scroll(to: NSPoint(x: 0, y: 4000))
        diff().reflectScrolledClipView(diff().contentView)
        settle()
        fake.edits.append(edit("c", lines: 1))
        settle()
        precondition(tab.selectedFile == "b" && abs(diff().contentView.bounds.minY - 4000) < 1, "\(diff().contentView.bounds)")
        fake.edits.append(edit("b", lines: 2))
        settle()
        precondition(abs(diff().contentView.bounds.minY - 4000) < 1)
        click(150, row + 64)
        precondition(tab.selectedFile == "c" && diff().contentView.bounds.minY < 1)

        // The selected file stays in front when another one takes its place.
        fake.edits.append(AgentEdit(id: "move", files: [FileEdit(path: "b", movedTo: "c")]))
        settle()
        let files = ChangedFile.list(fake.edits, in: shop)
        precondition(files.map(\.path) == ["a", "c"] && tab.selectedFile == files[1].id, "\(tab.selectedFile ?? "nil")")
    }
}
