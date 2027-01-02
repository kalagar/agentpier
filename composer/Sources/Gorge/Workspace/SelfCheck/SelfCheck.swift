import AppKit
import IOKit.pwr_mgt
import SwiftUI
import os

/// Short messages in the checks.
extension Draft: ExpressibleByStringLiteral {
    init(stringLiteral text: String) { self.init(text: text) }
}

extension SessionHistory {
    /// `Gorge --self-check`: both parsers against made-up conversations, then
    /// the rows of the message box, tab states, project and tab selection, the saved state, stopped chats, failed
    /// resumes, both agents with stubs, permission modes, images and files, mentions, Codex skills, cards in a tab, provider looks, leftover agents, past
    /// conversations, the search, the usage, the arrow keys in a chat, the days log, the zoom,
    /// formatted answers, the cards of edits, commands and reads, the side panel and its layout, and its changes, browser and side chat tabs.
    static func selfCheck() {
        // Neither the user's choices nor their file take part.
        PreferencesStore.fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            "\(UUID().uuidString)/preferences.json")
        defer {
            try? FileManager.default.removeItem(
                at: PreferencesStore.fileURL.deletingLastPathComponent())
        }
        checkAddedAccount()
        // The other checks see the dark look, whatever the Mac has.
        NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        checkLook()
        checkTextDirection()
        let recognized = try! TinyASR.transcript("""
            [{"text":"سلام،","start":0.1,"end":0.5},{"text":"Swift","start":0.6,"end":0.9}]
            []
            [{"text":"خوب است.","start":1.1,"end":1.8}]
            """)
        precondition(recognized == "سلام، Swift خوب است.")
        precondition((try? TinyASR.transcript(#"[{"start":0.1,"end":0.5}]"#)) == nil)
        var heard = LiveTranscript()
        func hear(_ line: String) -> String { heard.read(Data(line.utf8)) }
        precondition(hear(#"[{"type":"partial","open":[{"text":"Hello"}],"tail":[{"text":"I"}]}]"#) == "Hello I")
        precondition(hear(#"[{"type":"eou","at":3.1,"p":0.9},{"type":"commit","words":[{"text":"Hello."}]},{"type":"partial","open":[],"tail":[]}]"#) == "Hello.")
        precondition(hear(#"[{"type":"partial","open":[{"text":"Bye"}],"tail":[]}]"#) == "Hello. Bye")
        precondition(hear("not JSON") == "Hello. Bye")
        // Controls move to a new line before one is cut; the last stays at the right edge.
        let controls = [
            CGSize(width: 100, height: 34), CGSize(width: 80, height: 34),
            CGSize(width: 78, height: 36),
        ]
        func origins(_ width: CGFloat) -> [CGPoint] {
            WrappingRow(spacing: 10).frames(controls, width: width).map(\.origin)
        }
        precondition(
            origins(278) == [CGPoint(x: 0, y: 1), CGPoint(x: 110, y: 1), CGPoint(x: 200, y: 0)])
        precondition(
            origins(277) == [CGPoint(x: 0, y: 0), CGPoint(x: 110, y: 0), CGPoint(x: 199, y: 44)])
        precondition(
            origins(100) == [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 44), CGPoint(x: 22, y: 88)])

        func describe(_ items: [ChatItem]) -> [String] {
            items.map {
                "\($0.kind) \($0.kind == .tool ? "\($0.toolName) \($0.output ?? "nil") \($0.failed)" : $0.text)"
            }
        }
        let claude = parseClaude(
            Data(
                """
                not json
                {"type":"user","isMeta":true,"message":{"content":"hidden"}}
                {"type":"user","message":{"content":"Fix the bug"}}
                {"type":"assistant","isSidechain":true,"message":{"content":[{"type":"text","text":"subagent"}]}}
                {"type":"assistant","message":{"content":[{"type":"thinking","thinking":"hm"}]}}
                {"type":"assistant","message":{"content":[{"type":"tool_use","id":"t1","name":"Bash","input":{"command":"ls"}}]}}
                {"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"t1","is_error":true,"content":[{"type":"text","text":"boom"}]}]}}
                {"type":"assistant","message":{"content":[{"type":"text","text":"Done"}]}}
                {"type":"user","message":{"content":"<command-name>/cost</command-name><command-args>now</command-args>"}}
                {"type":"user","message":{"content":"<local-command-stdout>x</local-command-stdout>"}}
                {"type":"user","message":{"content":[{"type":"text","text":"<ide_opened_file>x</ide_opened_file>"},{"type":"text","text":"Then\\n\\n```\\n  a 👩🏻‍💻\\n```"}]}}
                {"type":"user","message":{"content":"<ci-monitor-event>x</ci-monitor-event>"}}
                {"type":"future-type","message":{"content":"?"}}
                {"type":"ai-title","aiTitle":"Bug fix"}
                """.utf8))
        precondition(
            describe(claude.items) == [
                "user Fix the bug", "tool Bash boom true", "assistant Done", "user /cost now",
                "user Then\n\n```\n  a 👩🏻‍💻\n```",
            ])
        precondition(claude.name == "Bug fix" && !claude.unreadable)
        precondition(parseClaude(Data("{\"type\":\"new\"}\n".utf8)).unreadable)

        // A fork sits under its original, which comes along when it is not shown.
        let chats = ["a", "b", "c"].map { PastConversation(id: $0, agent: .fallback, title: $0, last: Date()) }
        let nested = PastList.nest([chats[2], chats[1]], from: chats, links: [chats[2].key: chats[0].key])
        precondition(nested.map(\.conversation.id) == ["a", "c", "b"] && nested.map(\.depth) == [0, 1, 0])

        // A fork is cut after the answer, or before the own message.
        let turns = Data("""
        {"type":"user","uuid":"u1","message":{"content":"go"}}
        {"type":"assistant","uuid":"a1","message":{"content":[{"type":"text","text":"one"}]}}
        {"type":"user","uuid":"u2","message":{"content":"go"}}
        {"type":"assistant","uuid":"a2","message":{"content":[{"type":"text","text":"two"}]}}
        """.utf8)
        let segments = claudeSegments(turns), rows = parseClaude(turns).items
        func cut(_ row: Int) -> ChatFork.Cut? { ChatFork.pick(rows, rows[row].id).flatMap { ChatFork.cut(segments, $0) } }
        precondition([cut(0), cut(1), cut(2), cut(3)] == [.start, .after("a1"), .after("a1"), .after("a2")])
        precondition(claudeSegments(turns, upTo: "a1") == [.init(text: "go", anchor: "a1")])
        precondition(parseClaude(turns, upTo: "a1").items.map(\.text) == ["go", "one"])

        let codex = parseCodex([
            "preview": "Add tests",
            "turns": [
                [
                    "items": [
                        [
                            "type": "userMessage",
                            "content": [["type": "text", "text": "Add tests"]],
                        ],
                        ["type": "reasoning"],
                        [
                            "type": "commandExecution", "command": "ls", "aggregatedOutput": "a",
                            "exitCode": 1, "status": "failed",
                        ],
                        [
                            "type": "fileChange", "status": "completed",
                            "changes": [["path": "a.swift", "kind": ["type": "add"]]],
                        ],
                        ["type": "commandExecution", "command": "sleep", "status": "inProgress"],
                        ["type": "agentMessage", "text": "Added"],
                    ]
                ]
            ],
        ])
        precondition(
            describe(codex.items) == [
                "user Add tests", "tool Bash a true", "tool Edit add a.swift false",
                "tool Bash nil false", "assistant Added",
            ])
        precondition(codex.name == "Add tests")
        precondition(
            isMissing("invalid paginated history lineage for c1: missing source rollout")
                && !isMissing("Connection error."))
        checkTheme()
        checkZoom()
        checkTabs()
        MainActor.assumeIsolated { checkAttention() }
        let finderOnly = OpenTarget.installed { $0 == OpenTarget.finder.rawValue ? URL(filePath: "/") : nil }
        precondition(finderOnly.map(\.target) == [.finder])
        checkDaysLog()
        checkGitState()
        checkWorktrees()
        checkMarkdown()
        checkTools()
        MainActor.assumeIsolated {
            let awake = keepDisplayAwake()
            defer { ProcessInfo.processInfo.endActivity(awake) }
            // First: it runs the main queue, where a composer would look for real models.
            checkAgentProcesses()
            checkPast()
            checkStore()
            checkPins()
            checkSavedState()
            checkStopped()
            checkWorkspace()
            checkPastTabs()
            checkSearch()
            checkUsage()
            checkTabStrip()
            checkSidePanel()
            checkChanges()
            checkBrowser()
            checkWindowHeader()
            checkPanelLayout()
            checkProviders()
            checkRecall()
            checkLinks()
            checkSkillMentions()
            checkAttachments()
            checkMentions()
            checkMarkdownViews()
            checkToolViews()
        }
        checkLeftovers()
        print("Self-check passed.")
    }

    /// The checks that click in a window fail while the display sleeps, so this
    /// wakes it and keeps it on.
    @MainActor
    private static func keepDisplayAwake() -> NSObjectProtocol {
        var assertion = IOPMAssertionID(0)
        IOPMAssertionDeclareUserActivity("Gorge self-check" as CFString, kIOPMUserActiveLocal, &assertion)
        let end = Date().addingTimeInterval(10)
        while CGDisplayIsAsleep(CGMainDisplayID()) != 0, Date() < end { RunLoop.main.run(until: .now + 0.1) }
        precondition(CGDisplayIsAsleep(CGMainDisplayID()) == 0, "the self-check needs the screen on")
        return ProcessInfo.processInfo.beginActivity(options: .idleDisplaySleepDisabled, reason: "Gorge self-check")
    }

    /// The branch and count from `git status`: a rename is one file, a detached HEAD shows its commit.
    static func checkTextDirection() {
        let sample = "Codex نسخه ۲ را در فایل `src/main.swift` بررسی کن.\nOpen the file and run the tests.\n۱۲ تست (از ۱۵ تست) موفق بود."
        let text = NSMutableAttributedString(string: sample)
        TextDirection.apply(to: text)
        var found: [NSWritingDirection] = [], location = 0
        while location < text.length {
            found.append((text.attribute(.paragraphStyle, at: location, effectiveRange: nil) as! NSParagraphStyle).baseWritingDirection)
            location = (sample as NSString).paragraphRange(for: NSRange(location: location, length: 0)).upperBound
        }
        precondition(found == [.rightToLeft, .leftToRight, .rightToLeft] && text.string == sample, "paragraph directions")
        precondition(TextDirection.of("12 / 3 …") == .natural && TextDirection.of("Say سلام to them") == .leftToRight, "direction of odd lines")
        precondition(TextDirection.of("Codex و Claude Code را با GitHub Actions") == .rightToLeft, "Persian with English names")

        // A Persian run, spaces and half-spaces included, has one font. The rest keeps its own.
        let mixed = NSMutableAttributedString(string: "Run می خواهم\u{200C}ها now", attributes: [.font: Theme.Typeface.message])
        TextDirection.applyFont(to: mixed)
        var run = NSRange()
        let persian = mixed.attribute(.font, at: 4, longestEffectiveRange: &run, in: NSRange(location: 0, length: mixed.length)) as! NSFont
        precondition(persian.fontName == "DorostUnderline-Regular" && run == NSRange(location: 4, length: 11), "Persian font: \(persian.fontName) \(run)")
        precondition((mixed.attribute(.font, at: 0, effectiveRange: nil) as! NSFont).familyName == "Inter", "English font")
        precondition(Theme.Typeface.persian(matching: Theme.Typeface.text(14, .bold))?.fontName == "Vazirmatn-Bold", "bold Persian")
    }

    static func checkGitState() {
        func state(_ lines: String...) -> GitState? { GitState(status: lines.map { $0 + "\0" }.joined()) }
        let changed = state("# branch.oid 1234567890", "# branch.head main", "1 .M a", "2 R. b", "1 old name", "? c")
        precondition(changed?.branch == "main" && changed?.changed == 3)
        let detached = state("# branch.oid 1234567890", "# branch.head (detached)")
        precondition(detached?.branch == "1234567" && detached?.changed == 0)
        precondition(state() == nil)
    }

    /// Names, subfolder projects and removed worktrees, then real git: what
    /// holds a chat back, and a switch that git refuses.
    static func checkWorktrees() {
        let listed = [["worktree /a/app", "HEAD 1", "branch refs/heads/main"],
                      ["worktree /a/fix", "HEAD 2", "detached"],
                      ["worktree /w/7/app", "HEAD 3", "branch refs/heads/x/y"],
                      ["worktree /gone", "HEAD 4", "branch refs/heads/old", "prunable"]]
            .map { $0.map { $0 + "\0" }.joined() + "\0" }.joined()
        let trees = GitRepo.parse(listed, prefix: "sub/") { $0 == "/a/fix/sub" }
        precondition(trees.map(\.name) == ["app", "fix", "7/app"] && trees.map(\.linked) == [false, true, true])
        precondition(trees.map(\.branch) == ["main", nil, "x/y"])
        precondition(trees.map(\.folder) == ["/a/app", "/a/fix/sub", "/w/7/app"])

        let root = FileManager.default.temporaryDirectory.appendingPathComponent("gorge-git-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try! FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let done = DispatchSemaphore(value: 0)
        Task.detached {
            let app = root.appendingPathComponent("app").path
            func git(_ arguments: String..., in folder: String? = nil) async {
                let out = await GitRepo.run(folder ?? app, ["-c", "user.name=t", "-c", "user.email=t@t", "-c", "commit.gpgsign=false"] + arguments)
                precondition(out?.status == 0, out?.stderr ?? "no git")
            }
            await git("init", "-q", "-b", "main", app, in: root.path)
            await git("commit", "-q", "--allow-empty", "-m", "a")
            var why = await GitRepo.unfinished(app)
            precondition(why?.contains("main branch on the remote is unknown") == true)
            await git("clone", "-q", "--bare", app, root.path + "/remote.git", in: root.path)
            await git("remote", "add", "origin", root.path + "/remote.git")
            await git("fetch", "-q", "origin")
            await git("remote", "set-head", "origin", "main")
            why = await GitRepo.unfinished(app)
            precondition(why == nil)
            await git("worktree", "add", "-q", "-b", "side", root.path + "/side")
            try! Data().write(to: root.appendingPathComponent("side/new"))
            why = await GitRepo.unfinished(root.path + "/side")
            precondition(why == "1 uncommitted file.")
            await git("add", "new", in: root.path + "/side")
            await git("commit", "-q", "-m", "b", in: root.path + "/side")
            why = await GitRepo.unfinished(root.path + "/side")
            precondition(why == "1 commit not in origin/main.")
            let state = await GitState.read(root.path + "/side")
            precondition(state?.worktree == "side" && state?.branch == "side" && state?.branches == ["main", "side"])
            let refused = await GitRepo.switchBranch(app, to: "side")
            precondition(refused?.contains("side") == true)
            let main = await GitState.read(app)
            precondition(main?.worktree == nil && main?.branch == "main")

            // New worktrees: created from the folder's branch, removed only without work.
            let made = await GitRepo.addWorktree(app, into: root.appendingPathComponent("made"))
            precondition(made.tree?.branch?.hasPrefix("worktree-") == true, made.why)
            let new = made.tree!.root
            var unsaved = await GitRepo.unsaved(new)
            precondition(unsaved == [])
            try! Data().write(to: URL(fileURLWithPath: new).appendingPathComponent("work"))
            unsaved = await GitRepo.unsaved(new)
            precondition(unsaved == ["1 uncommitted file"])
            var kept = await GitRepo.removeWorktree(new, of: app)
            precondition(kept != nil && FileManager.default.fileExists(atPath: new))
            await git("add", "work", in: new)
            await git("commit", "-q", "-m", "c", in: new)
            unsaved = await GitRepo.unsaved(new)
            precondition(unsaved == ["1 commit of its own"])
            await git("reset", "-q", "--hard", "HEAD~1", in: new)
            kept = await GitRepo.removeWorktree(new, of: app)
            precondition(kept == nil && !FileManager.default.fileExists(atPath: new))
            let left = await GitRepo.branches(app)
            precondition(left == ["main", "side"])
            precondition(!GitRepo.owns(app) && GitRepo.owns(GitRepo.home.appending(path: "x").path))

            // No commit: git's reason, and nothing is made.
            await git("init", "-q", root.path + "/empty", in: root.path)
            let none = await GitRepo.addWorktree(root.path + "/empty", into: root.appendingPathComponent("made"))
            precondition(none.tree == nil && !none.why.isEmpty)
            done.signal()
        }
        precondition(done.wait(timeout: .now() + 30) == .success, "timed out")
    }

    /// A new chat that nothing may start.
    @MainActor
    static func unstarted(in project: Project) -> Session {
        Session(
            id: UUID(), agent: .fallback, project: project, preference: LaunchPreference(),
            chat: DeferredChat(project: project) { _ in preconditionFailure("started") })
    }

}
