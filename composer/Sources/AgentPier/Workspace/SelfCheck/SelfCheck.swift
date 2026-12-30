import AppKit
import SwiftUI
import os

/// Short messages in the checks.
extension Draft: ExpressibleByStringLiteral {
    init(stringLiteral text: String) { self.init(text: text) }
}

extension SessionHistory {
    /// `AgentPier --self-check`: both parsers against made-up conversations, then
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
        let finderOnly = OpenTarget.installed { $0 == OpenTarget.finder.rawValue ? URL(filePath: "/") : nil }
        precondition(finderOnly.map(\.target) == [.finder])
        checkDaysLog()
        checkGitState()
        checkMarkdown()
        checkTools()
        MainActor.assumeIsolated {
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
            checkAttachments()
            checkMentions()
            checkMarkdownViews()
            checkToolViews()
        }
        checkLeftovers()
        print("Self-check passed.")
    }

    /// The branch and count from `git status`: a rename is one file, a detached HEAD shows its commit.
    static func checkGitState() {
        func state(_ lines: String...) -> GitState? { GitState(status: lines.map { $0 + "\0" }.joined()) }
        let changed = state("# branch.oid 1234567890", "# branch.head main", "1 .M a", "2 R. b", "1 old name", "? c")
        precondition(changed?.branch == "main" && changed?.changed == 3)
        let detached = state("# branch.oid 1234567890", "# branch.head (detached)")
        precondition(detached?.branch == "1234567" && detached?.changed == 0)
        precondition(state() == nil)
    }

    /// A new chat that nothing may start.
    @MainActor
    static func unstarted(in project: Project) -> Session {
        Session(
            id: UUID(), agent: .fallback, project: project, preference: LaunchPreference(),
            chat: DeferredChat(project: project) { _ in preconditionFailure("started") })
    }

}
