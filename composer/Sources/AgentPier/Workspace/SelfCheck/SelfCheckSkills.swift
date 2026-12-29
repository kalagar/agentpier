import AppKit
import SwiftUI

extension SessionHistory {
    /// Skills from Codex: the list, the choice in both message boxes, what a
    /// turn holds, and every way in which a message comes back.
    @MainActor
    static func checkSkills(
        in root: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void,
        running: @escaping () -> Bool
    ) {
        // Only the name as a whole word keeps the skill.
        let review = Skill(name: "review", path: "/p/one/review/SKILL.md")
        precondition(
            ["$review", "$review ", " \n$review x", "$review\nx", "$review, please", "$review: x", "$review."]
                .allSatisfy(review.leads))
        precondition(
            ["", "review", "$", "$revie", "$review-agent", "$review_x x", "$reviews", "$review:x", "$review.md", "$review/x",
             "$review2", "$reviewé", "$Review", "x $review", "$$review"].allSatisfy { !review.leads($0) })
        precondition(Skill(name: "plum:water", path: "/p").leads("$plum:water now") && !Skill(name: "plum", path: "/p").leads("$plum:water now"))
        // Several messages as one: only the first name counts, and only if it was chosen.
        let plum = Skill(name: "plum:water", path: "/p/plum/SKILL.md")
        let one = Draft(text: "$review one", skill: review), two = Draft(text: "$plum:water two", skill: plum)
        precondition(Draft.joined([one, two]) == Draft(text: "$review one\n\n$plum:water two", skill: review))
        precondition(Draft.joined([two, one]).skill == plum && Draft.joined([]) == "")
        precondition(Draft.joined(["$review typed", one]).skill == nil && Draft.joined(["first", one]).skill == nil)
        precondition(Draft.joined([Draft(text: "", attachments: [Attachment(path: "/a")]), one]).skill == review)

        let folder = root.appendingPathComponent("skills")
        defer { try? FileManager.default.removeItem(at: folder) }
        for name in ["project/.agents/skills/scanned", "other", "broken", "bare", "home-a", "home-b"] {
            try! FileManager.default.createDirectory(at: folder.appendingPathComponent(name), withIntermediateDirectories: true)
        }
        try! Data("---\nname: real-name\ndescription: From the folder\n---\n".utf8)
            .write(to: folder.appendingPathComponent("project/.agents/skills/scanned/SKILL.md"))
        func skill(_ name: String, _ path: String, _ description: String = "Text", enabled: Bool = true, plugin: String? = nil) -> [String: Any] {
            ["name": name, "path": path, "description": description, "enabled": enabled, "scope": "user", "pluginId": plugin ?? NSNull()]
        }
        /// What Codex answers for an account and a folder.
        func answer(_ home: String, _ project: String, _ skills: [[String: Any]]) {
            let reply = ["data": [["cwd": "/x", "errors": [Any](), "skills": skills] as [String: Any]]]
            try! (JSONSerialization.data(withJSONObject: reply) + Data("\n".utf8)).write(to: folder.appendingPathComponent("\(home)-\(project).json"))
        }
        let long = "/" + Array(repeating: "a-very-long-folder-name", count: 12).joined(separator: "/")
        answer("home-a", "project", [
            skill("review", long + "/one/review/SKILL.md"), skill("off", "/p/off/SKILL.md", enabled: false),
            skill("review", long + "/two/review/SKILL.md"), skill("plum:water", "/plugins/plum/x1/SKILL.md", "Waters plants", plugin: "plum@future"),
        ])
        answer("home-a", "other", [skill("elsewhere", "/p/elsewhere/SKILL.md")])
        answer("home-b", "project", [skill("review", "/b/review/SKILL.md")])

        let log = folder.appendingPathComponent("log"), mode = folder.appendingPathComponent("mode")
        func received(_ method: String) -> [[String: Any]] {
            ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n")
                .compactMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }
                .filter { $0["method"] as? String == method }.map { $0["params"] as? [String: Any] ?? [:] }
        }
        /// What Codex does with the next message.
        func set(_ name: String) {
            try? FileManager.default.removeItem(at: log)
            try! Data("\(name)\n".utf8).write(to: mode)
        }
        stub(#"""
            cd_name=$(basename "$PWD"); home=$(basename "${CODEX_HOME:-none}")
            while IFS= read -r line; do
              printf '%s\n' "$line" >> '\#(log.path)'
              read -r mode < '\#(mode.path)'
              id=$(printf '%s' "$line" | sed 's/.*"id":\([0-9]*\).*/\1/')
              refuse() { printf '{"id":%s,"error":{"code":-32600,"message":"%s"}}\n' "$id" "$1"; }
              tell() { printf '{"method":"%s","params":{"threadId":"c1",%s}}\n' "$1" "$2"; }
              case $line in
                *'"method":"initialize"'*)
                  [ "$mode" = dead ] && { echo 'no codex here' >&2; exit 1; }
                  printf '{"id":%s,"result":{}}\n' "$id";;
                *'"method":"skills'*) printf '{"id":%s,"result":%s}\n' "$id" "$(cat '\#(folder.path)'/"$home-$cd_name.json")";;
                *'"method":"thread'*resume*'"'*|*'"method":"thread'*start*'"'*)
                  if [ "$mode" = gone ]; then refuse 'no rollout found for thread id c1'; else
                  printf '{"id":%s,"result":{"thread":{"id":"c1"},"approvalPolicy":"on-request","approvalsReviewer":"user","sandbox":{"type":"workspaceWrite"}}}\n' "$id"; fi;;
                *'"method":"turn'*start*'"'*)
                  message=$(printf '%s' "$line" | sed 's/.*"clientUserMessageId":"\([^"]*\)".*/\1/'); turn="t$$-$id"
                  case $mode in
                    refuse) refuse 'bad message';;
                    hang) ;;
                    *)
                      printf '{"id":%s,"result":{"turn":{"id":"%s"}}}\n' "$id" "$turn"
                      tell turn/started "\"turn\":{\"id\":\"$turn\"}"
                      if [ "$mode" = early ]; then tell turn/completed "\"turn\":{\"id\":\"$turn\",\"status\":\"failed\",\"error\":{\"message\":\"offline\"}}"; else
                      tell item/completed "\"item\":{\"type\":\"userMessage\",\"id\":\"u\",\"clientId\":\"$message\",\"content\":[]}"
                      tell item/completed "\"item\":{\"type\":\"agentMessage\",\"id\":\"a$turn\",\"text\":\"Done\"}"
                      tell turn/completed "\"turn\":{\"id\":\"$turn\",\"status\":\"completed\"}"; fi;;
                  esac;;
                *'"id":'*) refuse 'not in this check';;
              esac
            done
            """#)
        set("ok")

        let days = DaysLog.fileURL, accounts = AccountRegistry.accounts
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        AccountRegistry.accounts = ["a", "b"].map {
            AccountConfig(id: "codex-check-\($0)", provider: .codex, home: folder.appendingPathComponent("home-\($0)").path)
        }
        defer { (DaysLog.fileURL, AccountRegistry.accounts) = (days, accounts) }
        let a = AgentID(rawValue: "codex-check-a"), b = AgentID(rawValue: "codex-check-b")
        let project = Project(path: folder.appendingPathComponent("project").path, lastOpened: nil, isFavorite: false)
        let other = Project(path: folder.appendingPathComponent("other").path, lastOpened: nil, isFavorite: false)
        func list(_ agent: AgentID, _ project: Project, inLauncher: Bool = false) -> [Suggestion] {
            var found: [Suggestion]?
            Task { found = await SuggestionCatalog.load(agent: agent, directory: project.path, inLauncher: inLauncher) }
            wait { found != nil }
            return found!
        }

        // The names and descriptions of Codex. Both of one name, told apart; none that is off.
        let all = list(a, project)
        precondition(all.map(\.name) == ["$plum:water", "$review", "$review"] && all[0].detail == "Waters plants" && all[0].place == nil)
        precondition(all.compactMap(\.place) == [long + "/one/review/SKILL.md", long + "/two/review/SKILL.md"] && Set(all.map(\.id)).count == 3)
        let first = all[1].skill!, second = all[2].skill!
        precondition(second == Skill(name: "review", path: long + "/two/review/SKILL.md"))
        // Each account and folder has its own.
        precondition(list(a, other).map(\.name) == ["$elsewhere"] && list(b, project).map(\.skill?.path) == ["/b/review/SKILL.md"])
        precondition(received("skills/list").count == 3 && received("thread/start").isEmpty)
        // The launcher still looks into the folders, and has no skill to send.
        let scanned = list(a, project, inLauncher: true)
        precondition(scanned.contains(Suggestion(name: "$scanned", detail: "From the folder")) && scanned.allSatisfy { $0.skill == nil && $0.place == nil })
        precondition(received("skills/list").count == 3)

        // No answer is a failure, and asking again clears it. No skills is not one.
        let broken = Project(path: folder.appendingPathComponent("broken").path, lastOpened: nil, isFavorite: false)
        let bare = Project(path: folder.appendingPathComponent("bare").path, lastOpened: nil, isFavorite: false)
        func failed(_ project: Project) -> Bool { SuggestionCatalog.failed(agent: a, directory: project.path, inLauncher: false) }
        answer("home-a", "broken", [skill("late", "/p/late/SKILL.md")])
        answer("home-a", "bare", [])
        set("dead")
        precondition(list(a, broken).isEmpty && failed(broken) && !failed(project))
        set("ok")
        precondition(list(a, broken).map(\.name) == ["$late"] && !failed(broken))
        precondition(list(a, bare).isEmpty && !failed(bare))
        precondition(SuggestionCatalog.known(agent: a, directory: bare.path, inLauncher: false) == [])

        let store = SessionStore(folder: folder), controller = WorkspaceController(store: store)
        store.open(project)
        func newTab(_ agent: AgentID = AgentID(rawValue: "codex-check-a")) -> Session {
            controller.session(for: SavedTab(id: UUID(), project: project.path, agent: agent, permission: "askForApproval"), in: project, text: "")
        }
        func oldTab() -> Session {
            let tab = controller.session(
                for: SavedTab(id: UUID(), project: project.path, agent: a, permission: "askForApproval", conversation: "c1"), in: project, text: "")
            tab.chat.restored(Loaded())
            return tab
        }
        func end(_ tab: Session) {
            tab.stop()
            wait { !running() }
        }

        // Both message boxes, with keys as the window gets them.
        let image = Attachment(path: testImage(in: folder, "skill.png"))
        struct ChatHost: View {
            let session: Session
            var body: some View {
                ChatView(chat: session.chat, agent: session.agent, directory: session.project.path, draft: Bindable(session).chatDraft,
                         attachments: Bindable(session).chatAttachments, skill: Bindable(session).chatSkill,
                         suggestion: Bindable(session).suggestion, recalled: session.recalled != nil,
                         onArrow: session.recall, onAttach: session.attach, onNewChat: {})
            }
        }
        for isNew in [true, false] {
            set("ok")
            let tab = isNew ? newTab() : oldTab()
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 700, height: 700), styleMask: .titled, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = isNew ? NSHostingView(rootView: ComposerView(model: tab.setup!)) : NSHostingView(rootView: ChatHost(session: tab))
            defer { window.close() }
            func settle(_ time: TimeInterval = 0.05) { RunLoop.main.run(until: .now + time) }
            for _ in 0..<100 where !(window.firstResponder is PromptTextView) { settle() }
            let field = window.firstResponder as! PromptTextView
            func type(_ text: String) { field.insertText(text, replacementRange: field.selectedRange()); settle(0.4) }
            func press(_ code: UInt16, _ text: String) {
                NSApplication.shared.sendEvent(NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                    context: nil, characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code)!)
                settle()
            }
            func text() -> String { isNew ? tab.setup!.prompt : tab.chatDraft }
            func chosen() -> Skill? { isNew ? tab.setup!.skill : tab.chatSkill }
            settle(0.4)
            // Opened and closed: Codex starts nothing.
            type("$")
            press(53, "\u{1B}")
            precondition(text() == "$" && chosen() == nil && !tab.chat.started)
            // Typed only, so there is no guess.
            type("review")
            precondition(text() == "$review" && chosen() == nil)
            // The second of the two.
            press(125, "\u{F701}")
            press(36, "\r")
            precondition(text() == "$review " && chosen() == second && !tab.chat.started, "\(text()) \(String(describing: chosen()))")
            type("this")
            precondition(chosen() == second && received("turn/start").isEmpty)
            // The list opens at the choice. Another one takes its place, and an edited name has none.
            field.selectAll(nil)
            type("$review")
            press(126, "\u{F700}")
            press(48, "\t")
            precondition(text() == "$review " && chosen() == first)
            field.setSelectedRange(NSRange(location: 7, length: 0))
            type("-agent")
            precondition(text() == "$review-agent " && chosen() == nil)
            field.setSelectedRange(NSRange(location: 7, length: 6))
            type("")
            precondition(text() == "$review " && chosen() == nil)
            precondition(received("turn/start").isEmpty && !tab.chat.started)
            guard !isNew else { continue }
            // Only the name comes back, without its space, so the list opens again. Return keeps the choice.
            set("refuse")
            (tab.chatDraft, tab.chatSkill) = ("$review ", second)
            settle(0.4)
            precondition(tab.chat.send(Draft(text: tab.chatDraft, skill: tab.chatSkill)))
            tab.chatDraft = ""
            wait { !tab.busy }
            settle(0.4)
            precondition(tab.chatDraft == "$review" && tab.chatSkill == second)
            press(36, "\r")
            precondition(tab.chatDraft == "$review " && tab.chatSkill == second, "resent another skill")
            end(tab)
        }

        // A closed tab comes back with its choice, which is never written to disk.
        for isNew in [true, false] {
            let tab = isNew ? newTab() : oldTab()
            if isNew { (tab.setup!.prompt, tab.setup!.skill) = ("$review this", second) } else { (tab.chatDraft, tab.chatSkill) = ("$review this", second) }
            store.add(tab)
            store.save()
            let saved = try! String(contentsOf: folder.appendingPathComponent("drafts.json"), encoding: .utf8)
            precondition(saved.contains("$review this") && !saved.contains("a-very-long-folder-name"))
            store.close(tab)
            controller.reopenTab()
            let back = store.selected!
            precondition(back !== tab && (isNew ? back.setup!.prompt : back.chatDraft) == "$review this")
            precondition((isNew ? back.setup!.skill : back.chatSkill) == second, "reopened without its skill")
            store.close(back)
        }

        /// The turn that Codex received last, as AgentPier wrote it.
        func input() -> [NSDictionary] { received("turn/start").last!["input"] as! [NSDictionary] }
        func parts(_ text: String, _ skill: Skill?, _ image: Attachment? = nil) -> [NSDictionary] {
            [["type": "text", "text": text]] + (skill.map { [["type": "skill", "name": $0.name, "path": $0.path]] } ?? [])
                + (image.map { [["type": "localImage", "path": $0.path]] } ?? [])
        }
        /// As the button does.
        func send(_ tab: Session) {
            precondition(tab.chat.send(Draft(text: tab.chatDraft, attachments: tab.chatAttachments, skill: tab.chatSkill)))
            (tab.chatDraft, tab.chatAttachments) = ("", [])
            precondition(tab.chatSkill == nil)
        }
        func write(_ tab: Session, _ text: String, _ skill: Skill?, _ image: Attachment? = nil) {
            (tab.chatDraft, tab.chatSkill, tab.chatAttachments) = (text, skill, image.map { [$0] } ?? [])
        }

        // The first message of a chat holds the text, the second path and the image, once.
        set("ok")
        var tab = newTab(), setup = tab.setup!
        (setup.prompt, setup.skill, setup.attachments) = ("$review this", second, [image])
        setup.start()
        wait { tab.locked && !tab.busy }
        precondition(received("turn/start").count == 1 && input() == parts("$review this", second, image))
        precondition(setup.prompt.isEmpty && setup.skill == nil && tab.chat.items.map(\.text) == ["$review this", "Done"])
        // So does a later one. Then the name is gone, or longer.
        write(tab, "$review again", second, image)
        send(tab)
        wait { !tab.busy }
        precondition(received("turn/start").count == 2 && input() == parts("$review again", second, image))
        for edited in ["this", "$review-agent this"] {
            write(tab, "$review this", second)
            tab.chatDraft = edited
            send(tab)
            wait { !tab.busy }
            precondition(input() == parts(edited, nil))
            // Also if only the message knows it.
            precondition(tab.chat.send(Draft(text: edited, skill: second)))
            wait { !tab.busy }
            precondition(input() == parts(edited, nil))
        }
        // The name comes back by hand, which is no choice.
        write(tab, "$review this", second)
        tab.chatDraft = "$revie this"
        tab.chatDraft = "$review this"
        precondition(tab.chatSkill == nil)
        end(tab)

        // Another account or folder.
        for change in ["account", "folder"] {
            set("ok")
            tab = newTab()
            setup = tab.setup!
            (setup.prompt, setup.skill) = ("$review this", second)
            setup.selectAgent(a)
            setup.selectProject(project)
            precondition(setup.skill == second) // Nothing changed.
            if change == "account" { setup.selectAgent(b); setup.selectPermission(.askForApproval) } else { setup.selectProject(other) }
            precondition(setup.prompt == "$review this" && setup.skill == nil)
            setup.start()
            wait { tab.locked && !tab.busy }
            precondition(input() == parts("$review this", nil), change)
            end(tab)
        }

        // Each level is asked for as without a skill.
        for level in PermissionMode.offered(for: .codex) {
            let turns = [nil, second].map { skill -> NSDictionary in
                set("ok")
                let tab = oldTab()
                precondition(tab.chat.send("one"))
                wait { !tab.busy }
                tab.chat.setPermission(level)
                write(tab, "$review this", skill)
                send(tab)
                wait { !tab.busy }
                precondition(tab.chat.permission == level && input() == parts("$review this", skill))
                let turn = received("turn/start").last!.filter { !["input", "clientUserMessageId"].contains($0.key) }
                end(tab)
                return turn as NSDictionary
            }
            precondition(turns[0] == turns[1] && (turns[0]["sandboxPolicy"] == nil) == (level == .askForApproval))
        }

        // Every way back: refused, stopped before Codex took it, ended early,
        // not started, and a conversation that is gone.
        for way in ["refuse", "hang", "early", "dead", "gone"] {
            set(way)
            tab = oldTab()
            write(tab, "$review this", second, image)
            send(tab)
            if way == "hang" {
                wait { !received("turn/start").isEmpty }
                tab.chat.interrupt()
            }
            wait { !tab.busy }
            precondition(tab.chatDraft == "$review this" && tab.chatAttachments == [image] && tab.chatSkill == second, way)
            wait { way == "refuse" || way == "early" || !running() }
            set("ok")
            if way == "gone" {
                precondition(tab.chat.ended)
                store.add(tab)
                controller.newChat(from: tab)
                let new = store.selected!
                precondition(new !== tab && tab.chatSkill == nil && new.setup!.skill == second)
                new.setup!.start()
                wait { new.locked && !new.busy }
                precondition(input() == parts("$review this", second, image))
                end(new)
            } else {
                send(tab)
                wait { !tab.busy }
                precondition(input() == parts("$review this", second, image), way)
            }
            end(tab)
        }
        // A new chat whose program does not run, with text typed since.
        set("dead")
        tab = newTab()
        setup = tab.setup!
        (setup.prompt, setup.skill, setup.attachments) = ("$review this", second, [image])
        setup.start()
        wait { tab.locked && !tab.busy && !running() }
        precondition(tab.chatDraft == "$review this" && tab.chatAttachments == [image] && tab.chatSkill == second)
        end(tab)
        setup.startFailed("reason", Draft(text: "$review this", skill: second))
        precondition(setup.prompt == "$review this" && setup.skill == second)

        // Two waiting messages come back at once, or one after the other. A third is being written.
        for way in ["dead", "hang"] {
            set(way)
            tab = oldTab()
            write(tab, "$review one", second)
            send(tab)
            write(tab, "$plum:water two", all[0].skill)
            send(tab)
            write(tab, "$review three", first)
            if way == "hang" {
                wait { !received("turn/start").isEmpty }
                tab.chat.interrupt()
            }
            wait { !tab.busy && !running() }
            let whole = "$review one\n\n$plum:water two\n\n$review three"
            precondition(tab.chatDraft == whole && tab.chatSkill == second, way)
            set("ok")
            send(tab)
            wait { !tab.busy }
            precondition(received("turn/start").count == 1 && input() == parts(whole, second))
            end(tab)
        }
    }
}
