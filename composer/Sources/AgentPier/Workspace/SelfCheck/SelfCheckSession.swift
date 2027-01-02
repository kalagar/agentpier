import AppKit
import SwiftUI
import os

extension SessionHistory {
    /// Codex in a tab: the pause before Allow, subagents, and turns that fail.
    @MainActor
    static func checkTab(
        in folder: URL, codex: (String) -> Void, wait: (() -> Bool) -> Void, go: () -> Void,
        hold: String,
        running: @escaping () -> Bool, parameters: (String) -> [[String: Any]],
        received: @escaping () -> [[String: Any]]
    ) {
        let days = DaysLog.fileURL
        let accounts = AccountRegistry.accounts
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        defer { (DaysLog.fileURL, AccountRegistry.accounts) = (days, accounts) }
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let store = SessionStore(folder: folder)
        let controller = WorkspaceController(store: store)
        store.open(project)
        func start(_ provider: String = "codex", _ make: ((Draft) -> any AgentChat)? = nil) -> (
            tab: Session, chat: DeferredChat
        ) {
            let agent = AgentID(rawValue: provider)
            let chat = DeferredChat(project: project) {
                make?($0)
                    ?? CodexChat(
                        agent: agent, directory: folder.path, model: nil, effort: nil, prompt: $0,
                        tab: UUID())
            }
            let tab = Session(
                id: UUID(), agent: agent, project: project, preference: LaunchPreference(),
                chat: chat)
            store.add(tab)
            store.add(unstarted(in: project))  // Selected instead.
            precondition(chat.send("one"))
            return (tab, chat)
        }
        func end(_ chat: DeferredChat) {
            chat.stop()
            wait { !running() }
            store.sessions.forEach(store.close)
        }
        func texts(_ chat: DeferredChat) -> [String] { chat.items.map(\.text) }
        func decision(_ number: Int) -> String? {
            (received().last { $0["method"] == nil && $0["id"] as? Int == number }?["result"]
                as? [String: Any])?["decision"] as? String
        }
        /// Shows that the messages before it were handled.
        func mark(_ text: String) -> String {
            #"item completed '{"type":"agentMessage","id":"\#(text)","text":"\#(text)"}'"#
        }
        func waitFor(_ text: String, in chat: DeferredChat) {
            wait { chat.items.contains { $0.text == text } }
        }
        let long = Duration.seconds(-1)
        let short = Duration.milliseconds(-500)

        // Allow counts after a second on screen, Deny at once. A double click
        // allows the first card only.
        codex(
            "open start; turn t1; command 1 one; command 2 two; command 3 three; command 4 four; ask never"
        )
        var (tab, chat) = start()
        wait { chat.approvals.count == 4 }
        var cards = chat.approvals
        chat.allow(cards[0], always: false, answers: nil)  // Not on screen yet.
        for time in [Duration.zero, short] {
            chat.cardShown(cards[0], at: .now + time)
            for always in [false, true] { chat.allow(cards[0], always: always, answers: nil) }
        }
        chat.cardShown(cards[0], at: .now + long)
        chat.cardShown(nil)  // Covered again.
        chat.allow(cards[0], always: false, answers: nil)
        precondition(chat.approvals.count == 4)
        chat.cardShown(cards[0], at: .now + long)
        for _ in 0..<2 { chat.allow(chat.approvals[0], always: false, answers: nil) }
        precondition(chat.approvals.map(\.id) == cards.dropFirst().map(\.id))
        chat.cardShown(cards[1])
        chat.allow(cards[1], always: false, answers: nil)
        chat.deny(cards[1])
        chat.cardShown(cards[2], at: .now + long)
        chat.allow(cards[2], always: true, answers: nil)
        precondition(chat.approvals.map(\.id) == [cards[3].id])
        wait { decision(3) != nil }
        precondition([1, 2, 3, 4].map(decision) == ["accept", "decline", "accept", nil])
        end(chat)

        // A file change that is updated: Allow for the old content does nothing,
        // the new one starts the pause again, and Deny always works. The same
        // content again is no change.
        func change(_ text: String) -> String {
            #""itemId":"f","changes":[{"path":"/x/a","kind":{"type":"add"},"diff":"\#(text)"}]"#
        }
        codex(
            """
            open start; turn t1; item started '{"type":"fileChange","id":"f","changes":[{"path":"/x/a","kind":{"type":"add"},"diff":"old"}]}'
            request 3 item/fileChange/requestApproval '"itemId":"f"'; \(hold)
            tell item/fileChange/patchUpdated '\(change("old"))'; \(mark("same")); \(hold)
            tell item/fileChange/patchUpdated '\(change("new"))'; ask never
            """)
        (tab, chat) = start()
        wait { chat.approvals.count == 1 }
        cards = chat.approvals
        chat.cardShown(cards[0], at: .now + long)
        go()
        waitFor("same", in: chat)
        precondition(chat.approvals[0].shownID == cards[0].shownID)
        go()
        wait { chat.approvals[0].blocks[0].text == "new" }
        precondition(chat.approvals[0].shownID != cards[0].shownID)
        chat.allow(cards[0], always: false, answers: nil)
        chat.allow(chat.approvals[0], always: false, answers: nil)
        chat.cardShown(chat.approvals[0])
        chat.allow(chat.approvals[0], always: false, answers: nil)
        precondition(
            chat.approvals.count == 1 && chat.approvals[0].blocks[0].text == "new"
                && decision(3) == nil)
        chat.deny(cards[0])
        wait { decision(3) == "decline" }
        precondition(chat.approvals.isEmpty)
        end(chat)

        // Subagents keep the tab, and the app behind a closed window, working
        // until the last one ends, also one that a subagent started.
        func sub(_ step: String, _ turn: String, _ thread: String, _ status: String = "completed")
            -> String
        {
            #"tell turn/\#(step) '"turn":{"id":"\#(turn)","status":"\#(status)"}' \#(thread)"#
        }
        codex(
            """
            open start; turn t1; \(sub("started", "s1", "c2")); finish t1; \(sub("completed", "s0", "c2")); \(mark("M")); \(hold)
            \(sub("started", "s2", "c3")); \(sub("completed", "s1", "c2")); \(mark("N")); \(hold); \(sub("completed", "s2", "c3", "interrupted")); ask never
            """)
        (tab, chat) = start()
        for text in ["M", "N"] {
            waitFor(text, in: chat)
            precondition(
                chat.busy && controller.isWorking && store.state(of: tab) == .working
                    && chat.turn.finished == 0)
            go()
        }
        wait { !chat.busy }
        precondition(
            !controller.isWorking && store.state(of: tab) == .finished && chat.turn.finished == 1)
        end(chat)

        // Stop while only a subagent works, with its card open: Codex ends, which
        // ends the command. There is no main turn to interrupt.
        codex(
            "open start; turn t1; \(sub("started", "s1", "c2")); finish t1; command 5 five c2 s1; \(mark("M")); ask never"
        )
        (tab, chat) = start()
        waitFor("M", in: chat)
        precondition(store.state(of: tab) == .needsYou)
        chat.interrupt()
        precondition(
            !chat.busy && chat.approvals.isEmpty && store.state(of: tab) == .stopped
                && chat.turn.finished == 0)
        wait { !running() }
        precondition(
            parameters("turn/interrupt").isEmpty && decision(5) == nil
                && texts(chat) == ["one", "M"])
        codex("open; turn t2; text a A; finish t2; ask never")
        precondition(chat.send("two"))
        wait { !chat.busy }
        precondition(texts(chat) == ["one", "M", "two", "A"] && store.state(of: tab) == .finished)
        end(chat)

        // A message that gets no reply does not end a subagent.
        codex(
            "open start; turn t1; \(sub("started", "s1", "c2")); finish t1; \(mark("M")); ask 'turn??start'; sleep 1; \(mark("N")); \(sub("completed", "s1", "c2")); ask never"
        )
        (tab, chat) = start()
        waitFor("M", in: chat)
        let timeout = CodexChat.replyTimeout
        CodexChat.replyTimeout = .milliseconds(300)
        precondition(chat.send("two"))
        wait { !chat.busy && !running() }
        CodexChat.replyTimeout = timeout
        precondition(
            texts(chat) == ["one", "M", "N", "Codex did not answer."] && tab.chatDraft == "two")
        end(chat)

        // A turn that failed stops its tab, unless a later one ends well while a
        // subagent still works.
        codex(
            """
            open start; turn t1; finish t1 failed '{"message":"offline"}'; turn t2; \(sub("started", "s1", "c2")); finish t2 failed '{"message":"again"}'
            turn t3; finish t3; \(sub("completed", "s1", "c2")); ask never
            """)
        (tab, chat) = start()
        wait { !chat.busy }
        precondition(
            store.state(of: tab) == .stopped && texts(chat) == ["one", "offline"]
                && chat.turn.finished == 0)
        precondition(chat.send("two"))
        waitFor("again", in: chat)
        precondition(chat.busy && chat.send("three"))
        wait { !chat.busy }
        precondition(store.state(of: tab) == .finished)
        end(chat)

        // Codex ends while only a subagent works.
        codex(
            "open start; turn t1; \(sub("started", "s1", "c2")); finish t1; \(mark("M")); \(hold); exit 1"
        )
        (tab, chat) = start()
        waitFor("M", in: chat)
        go()
        wait { !chat.busy && !running() }
        precondition(
            texts(chat) == ["one", "M", "Codex stopped before finishing."]
                && store.state(of: tab) == .stopped && chat.turn.finished == 0)
        end(chat)

        // Codex ends while nothing waits for it: no word about it.
        codex("open start; turn t1; finish t1; \(hold); exit 1")
        (tab, chat) = start()
        wait { !chat.busy }
        go()
        wait { !running() }
        precondition(texts(chat) == ["one"] && !chat.turn.stopped && tab.openCard == nil)
        end(chat)

        // From a saved tab to the process: account, folder, conversation, model
        // and effort. A card marks the tab, and is named before it is lost.
        let home = folder.appendingPathComponent("account").path
        AccountRegistry.accounts += [
            AccountConfig(id: "check-codex", provider: .codex, label: "Check", home: home)
        ]
        codex(
            "printf '{\"home\":\"%s\",\"folder\":\"%s\"}\\n' \"$CODEX_HOME\" \"$(pwd -P)\" >> \"$log\"; ask initialize; reply '{}'; ask 'thread??start'; opened auto_review; ask 'thread??resume'; opened auto_review; turn t1; question q; command 1 one c2 s1; finish t1; ask never"
        )
        let saved = SavedTab(
            id: UUID(), project: project.path, agent: AgentID(rawValue: "check-codex"), model: "m7",
            effort: "low", voice: "tinyasr-de", conversation: "c9")
        tab = controller.session(for: saved, in: project, text: "")
        chat = tab.chat
        // The chat's own voice comes back, also when its model is not here.
        precondition(tab.voice.id == "tinyasr-de" && tab.saved.voice == "tinyasr-de")
        store.add(tab)
        chat.restored(Loaded(name: "plum\nmore"))
        precondition(chat.send("one") && tab.openCard == nil)
        wait { !chat.busy }
        let process = received()[0]
        let turn = parameters("turn/start")[0]
        precondition(process["home"] as? String == home)
        // The account's level, not the conversation's last one.
        precondition(
            chat.permission == .approveForMe
                && parameters("thread/resume")[0]["approvalsReviewer"] as? String == "auto_review")
        precondition(
            process["folder"] as? String == realpath(folder.path, nil).map { String(cString: $0) })
        precondition(
            parameters("thread/resume")[0]["threadId"] as? String == "c9"
                && parameters("thread/start") as? [[String: Bool]] == [["ephemeral": true]])
        precondition(turn["model"] as? String == "m7" && turn["effort"] as? String == "low")
        precondition(store.state(of: tab) == .needsYou && !controller.isWorking)
        precondition(
            tab.openCard
                == "Check is waiting for an answer to its question in “plum”, with 1 more behind it."
        )
        end(chat)

        // Claude has the pause too. It works while it asks, so its card needs no name.
        let fake = Fake()
        (tab, chat) = start("claude-personal") { _ in fake }
        fake.approvals = [ApprovalRequest(id: "c", toolName: "Bash", input: [:], suggestions: [])]
        chat.cardShown(fake.approvals[0])
        chat.allow(fake.approvals[0], always: false, answers: nil)
        precondition(fake.allowed == 0 && tab.openCard == nil)
        chat.cardShown(fake.approvals[0], at: .now + long)
        chat.allow(fake.approvals[0], always: false, answers: nil)
        // A question needs an answer first, so it has no pause.
        chat.allow(
            ApprovalRequest(
                id: "q", toolName: ApprovalRequest.question, input: [:], suggestions: []),
            always: false, answers: [:])
        precondition(fake.allowed == 2)

        // Typed text stays as it is, also when it passes a choice. What was
        // entered last counts.
        var answers = QuestionAnswers()
        for text in ["T", "Tea", "Tea ", "Tea with milk "] {
            answers.type(text, for: "q")
            precondition(
                answers.typed["q"] == text && answers["q"] == text && answers.chosen["q"] == nil)
        }
        answers.choose("Tea", for: "q", multiple: false)
        answers.type("", for: "q")  // The emptied field reports itself.
        precondition(answers["q"] == "Tea" && answers.typed["q"] == nil)
        answers.choose("Coffee", for: "q", multiple: false)
        precondition(answers["q"] == "Coffee")
        answers.type("Water", for: "q")
        precondition(
            answers["q"] == "Water" && answers.chosen["q"] == nil && answers["other"] == nil)
        for label in ["Milk, warm", "Sugar", "Ice", "Sugar"] {
            answers.choose(label, for: "q", multiple: true)
        }
        precondition(answers["q"] == "Milk, warm, Ice")
        answers.type(" ", for: "q")
        precondition(answers["q"] == nil)
    }

}
