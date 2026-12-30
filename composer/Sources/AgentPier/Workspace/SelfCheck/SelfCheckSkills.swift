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
        // Only the name as a whole word counts.
        let review = Skill(name: "review", path: "/p/one/review/SKILL.md")
        precondition(
            ["$review", "$review ", " \n$review x", "$review\nx", "$review, please", "$review: x", "$review.", "x $review",
             "($review)", "[$review]", "{$review}", "a\t$review?!", "👍$x 👍 $review 👍"]
                .allSatisfy(review.isNamed))
        precondition(
            ["", "review", "$", "$revie", "$review-agent", "$review_x x", "$reviews", "$review:x", "$review.md", "$review/x",
             "$review2", "$reviewé", "$Review", "$$review", "a$review", "x@b.$review", "https://x.dev/$review", "👍$review"]
                .allSatisfy { !review.isNamed(in: $0) })
        precondition(Skill(name: "plum:water", path: "/p").isNamed(in: "$plum:water now") && !Skill(name: "plum", path: "/p").isNamed(in: "$plum:water now"))
        // A later choice of one name replaces the earlier one.
        let other2 = Skill(name: "review", path: "/p/two/review/SKILL.md"), plum = Skill(name: "plum:water", path: "/p/plum/SKILL.md")
        precondition([review, plum].choosing(other2) == [plum, other2])
        // Several messages as one: of one name, the lower message counts.
        let one = Draft(text: "$review one", skills: [review]), two = Draft(text: "$plum:water two", skills: [plum])
        precondition(Draft.joined([one, two]) == Draft(text: "$review one\n\n$plum:water two", skills: [review, plum]))
        let lower = Draft(text: "and $review", skills: [other2])
        precondition(Draft.joined([one, lower]).skills == [other2] && Draft.joined([lower, one]).skills == [review])
        // One whose name was removed stays, behind a named one, also in an empty message.
        precondition(Draft.joined([one, Draft(text: "no name", skills: [other2])]).skills == [review])
        precondition(Draft.joined([Draft(text: "", skills: [review]), two]).skills == [review, plum])
        precondition(Draft(text: "$5 a@b.com https://x.dev/$build $build").namedSkills.isEmpty)

        // `$` words that list skills: at the cursor, at the end of the word.
        for (text, word) in [("$", ""), ("use $bu", "bu"), ("($bu", "bu"), ("[$bu", "bu"), ("{$bu", "bu"), ("a\n$bu", "bu"), ("👍 $bu", "bu")] {
            precondition(Mention(in: text, cursor: text.utf16.count, skill: true)?.query == word, text)
        }
        for text in ["a$bu", "$$bu", "https://x.dev/$bu", "a@b.$bu", "👍$bu", "$bu ", "no"] {
            precondition(Mention(in: text, cursor: text.utf16.count, skill: true) == nil, text)
        }
        precondition(Mention(in: "$build", cursor: 3, skill: true) == nil && Mention(in: "($bu)", cursor: 4, skill: true) != nil)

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
                *'"method":"skills'*) reply=$(cat '\#(folder.path)'/"$home-$cd_name.json"); [ "$mode" = slow ] && sleep 1
                  printf '{"id":%s,"result":%s}\n' "$id" "$reply";;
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

        // Refresh asks Codex to read its skills again.
        func refresh(_ project: Project) -> [Suggestion] {
            var found: [Suggestion]?
            Task { found = await SuggestionCatalog.load(agent: a, directory: project.path, inLauncher: false, force: true) }
            wait { found != nil }
            return found!
        }
        set("ok")
        _ = refresh(broken)
        precondition(received("skills/list").map { $0["forceReload"] as? Bool } == [true] && received("turn/start").isEmpty)

        // A chosen skill is checked against the last list.
        let late = Skill(name: "late", path: "/p/late/SKILL.md")
        func hold(_ skill: Skill, _ project: Project) -> String? {
            SuggestionCatalog.hold(Draft(text: "$late now", skills: [skill]), agent: a, directory: project.path)
        }
        precondition(hold(late, broken) == nil)
        precondition(hold(Skill(name: "late", path: ""), broken)?.contains("Choose $late again") == true)
        precondition(SuggestionCatalog.hold(Draft(text: "no name", skills: [late]), agent: a, directory: broken.path) == nil)
        set("dead")
        _ = refresh(broken)
        precondition(hold(late, broken)?.contains("couldn’t check") == true)
        // An older reply does not replace a newer one.
        set("slow")
        var older: [Suggestion]?
        Task { older = await SuggestionCatalog.load(agent: a, directory: broken.path, inLauncher: false, force: true) }
        wait { !received("skills/list").isEmpty }
        answer("home-a", "broken", [skill("late", "/moved/late/SKILL.md")])
        try! Data("ok\n".utf8).write(to: mode)
        precondition(refresh(broken).first?.skill?.path == "/moved/late/SKILL.md")
        wait { older != nil }
        precondition(SuggestionCatalog.known(agent: a, directory: broken.path, inLauncher: false)?.first?.skill?.path == "/moved/late/SKILL.md")
        precondition(hold(late, broken)?.contains("no longer available") == true)
        // Codex's notice reads the account's lists again.
        answer("home-a", "broken", [skill("added", "/p/added/SKILL.md")])
        // Also when several chats report one change.
        try? FileManager.default.removeItem(at: log)
        SuggestionCatalog.changed(a)
        SuggestionCatalog.changed(a)
        wait { SuggestionCatalog.known(agent: a, directory: broken.path, inLauncher: false)?.first?.name == "$added" }
        RunLoop.main.run(until: .now + 1)
        precondition(received("skills/list").count == 4, "one lookup for each folder, \(received("skills/list").count)")

        // Only the name is written, and after a relaunch it must be chosen again.
        let draft = SavedDraft(tab: SavedTab(id: UUID(), project: broken.path, agent: a, permission: "askForApproval"), text: "$late now", skills: [late])
        let written = try! JSONEncoder().encode(draft)
        precondition(!String(decoding: written, as: UTF8.self).contains("SKILL.md"))
        precondition(try! JSONDecoder().decode(SavedDraft.self, from: written).restoredSkills == [Skill(name: "late", path: "")])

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
        func stop(_ tab: Session) {
            tab.stop()
            wait { !running() }
        }

        // A stale skill holds Return in both message boxes, and a waiting message comes back.
        set("ok")
        _ = list(a, project)
        let gone = Draft(text: "$review this", skills: [Skill(name: "review", path: "/gone/SKILL.md")])
        let held = oldTab()
        precondition(!held.chat.send(gone) && !held.chat.started && held.chat.items.last?.text.contains("$review") == true)
        precondition(held.chat.send(Draft(text: "plain", skills: [])))
        wait { !received("turn/start").isEmpty }
        stop(held)
        set("ok")
        let fresh = newTab()
        (fresh.setup!.prompt, fresh.setup!.skills) = (gone.text, gone.skills)
        fresh.setup!.start()
        precondition(fresh.setup!.errorMessage?.contains("$review") == true && !fresh.chat.started && fresh.setup!.prompt == gone.text)
        let waiting = oldTab()
        try! waiting.chat.start(gone)
        wait { waiting.chatDraft == gone.text }
        precondition(waiting.chatSkills == gone.skills && received("turn/start").isEmpty)
        stop(waiting)

        // Both message boxes, with keys as the window gets them.
        let image = Attachment(path: testImage(in: folder, "skill.png"))
        struct ChatHost: View {
            let session: Session
            var body: some View {
                ChatView(chat: session.chat, agent: session.agent, directory: session.project.path, draft: Bindable(session).chatDraft,
                         attachments: Bindable(session).chatAttachments, skills: Bindable(session).chatSkills,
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
            func chosen() -> [Skill] { isNew ? tab.setup!.skills : tab.chatSkills }
            func named() -> [Skill] { Draft(text: text(), skills: chosen()).namedSkills }
            settle(0.4)
            // Opened and closed: Codex starts nothing.
            type("$")
            press(53, "\u{1B}")
            precondition(text() == "$" && chosen().isEmpty && !tab.chat.started)
            // Typed only, so there is no guess.
            type("review")
            precondition(text() == "$review" && chosen().isEmpty)
            // The second of the two.
            press(125, "\u{F701}")
            press(36, "\r")
            precondition(text() == "$review " && chosen() == [second] && !tab.chat.started, "\(text()) \(chosen())")
            type("this")
            precondition(chosen() == [second] && received("turn/start").isEmpty)
            // The list opens at the choice. Another one takes its place, and an edited name sends none.
            field.selectAll(nil)
            type("$review")
            press(126, "\u{F700}")
            press(48, "\t")
            precondition(text() == "$review " && chosen() == [first])
            field.setSelectedRange(NSRange(location: 7, length: 0))
            type("-agent")
            precondition(text() == "$review-agent " && named().isEmpty)
            field.setSelectedRange(NSRange(location: 7, length: 6))
            type("")
            precondition(text() == "$review " && named() == [first])
            precondition(received("turn/start").isEmpty && !tab.chat.started)

            // Several skills in one text, each in place of its own word.
            func clear() {
                field.selectAll(nil)
                type("")
                if isNew { tab.setup!.skills = [] } else { tab.chatSkills = [] }
                field.undoManager!.removeAllActions()
            }
            func put(_ cursor: Int) { field.setSelectedRange(NSRange(location: cursor, length: 0)); settle(0.4) }
            func end() -> Int { field.string.utf16.count }
            let water = all[0].skill!
            clear()
            type("👍 Use  then 👍 on @File.swift now")
            put(7)
            type("$plum")
            // Closed, then typed on: the list is back.
            press(53, "\u{1B}")
            precondition(text() == "👍 Use $plum then 👍 on @File.swift now" && chosen().isEmpty)
            type(":wat")
            press(48, "\t")
            precondition(text() == "👍 Use $plum:water then 👍 on @File.swift now" && chosen() == [water], text())
            precondition(field.selectedRange() == NSRange(location: 19, length: 0), "\(field.selectedRange())")
            put((text() as NSString).range(of: " on").location)
            type(" ($rev")
            press(36, "\r")
            precondition(text() == "👍 Use $plum:water then 👍 ($review on @File.swift now" && chosen() == [water, first], text())
            precondition(named() == [water, first] && received("turn/start").isEmpty && !tab.chat.started)
            // Undo takes back the name and the choice together.
            field.undoManager!.undo()
            settle(0.4)
            precondition(text() == "👍 Use $plum:water then 👍 ($rev on @File.swift now" && chosen() == [water], "\(text()) \(chosen())")
            field.undoManager!.redo()
            settle(0.4)
            precondition(chosen() == [water, first] && named() == [water, first], "\(chosen())")

            // The other one of a name replaces the earlier choice, until Undo.
            clear()
            type("$rev")
            press(36, "\r")
            type("and $rev")
            press(125, "\u{F701}")
            press(36, "\r")
            precondition(text() == "$review and $review " && chosen() == [second], "\(text()) \(chosen())")
            // Opened again on the word, the list is at that choice.
            put(end() - 1)
            press(36, "\r")
            precondition(chosen() == [second], "replaced by the other one")
            field.undoManager!.undo()
            field.undoManager!.undo()
            settle(0.4)
            precondition(text() == "$review and $rev" && chosen() == [first], "\(text()) \(chosen())")

            // A removed name counts again once it is back, typed or pasted.
            clear()
            type("$plum")
            press(36, "\r")
            field.selectAll(nil)
            type("gone")
            precondition(chosen() == [water] && named().isEmpty)
            field.selectAll(nil)
            type("back: $plum:water")
            precondition(named() == [water])

            // A choice of another account or folder does not come back with Undo.
            if isNew {
                clear()
                type("$rev")
                press(36, "\r")
                type("$rev")
                press(125, "\u{F701}")
                press(36, "\r")
                tab.setup!.selectProject(other)
                settle(0.4)
                field.undoManager!.undo()
                settle(0.4)
                precondition(chosen().isEmpty, "\(chosen())")
                tab.setup!.selectProject(project)
                settle(0.4)
            }
            guard !isNew else { continue }
            clear()
            // Only the name comes back, without its space, so the list opens again. Return keeps the choice.
            set("refuse")
            (tab.chatDraft, tab.chatSkills) = ("$review ", [second])
            settle(0.4)
            precondition(tab.chat.send(Draft(text: tab.chatDraft, skills: tab.chatSkills)))
            (tab.chatDraft, tab.chatSkills) = ("", [])
            wait { !tab.busy }
            settle(0.4)
            precondition(tab.chatDraft == "$review" && tab.chatSkills == [second])
            press(36, "\r")
            precondition(tab.chatDraft == "$review " && tab.chatSkills == [second], "resent another skill")
            stop(tab)
        }

        // A message box that is gone leaves no Undo step of its own behind.
        do {
            @MainActor final class Owner: NSObject, NSTextViewDelegate {
                let manager = UndoManager()
                func undoManager(for view: NSTextView) -> UndoManager? { manager }
            }
            let owner = Owner(), view = NSTextView()
            (view.delegate, view.allowsUndo, view.string) = (owner, true, "$r")
            var chosen: [Skill] = []
            var link: EditorLink? = EditorLink()
            link!.textView = view
            link!.choose(first, replacing: NSRange(location: 0, length: 2), in: Binding(get: { chosen }, set: { chosen = $0 }))
            link = nil
            owner.manager.undo()
            precondition(view.string == "$r" && chosen == [first], view.string)
        }

        // A new tab that opened on Copilot, then switched to Codex, chooses too.
        do {
            set("ok")
            let tab = newTab(.copilot)
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 700, height: 700), styleMask: .titled, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: ComposerView(model: tab.setup!))
            defer { window.close() }
            func settle() { RunLoop.main.run(until: .now + 0.4) }
            for _ in 0..<100 where !(window.firstResponder is PromptTextView) { settle() }
            let field = window.firstResponder as! PromptTextView
            field.clipboard = NSPasteboard.withUniqueName()
            defer { field.clipboard.releaseGlobally() }
            field.clipboard.clearContents()
            field.clipboard.setData(testImageData(.tiff), forType: .tiff)
            precondition(!field.registeredDraggedTypes.contains(.tiff))
            tab.setup!.selectAgent(a)
            settle()
            // Files can be pasted and dropped now, and not again on Copilot.
            precondition(field.registeredDraggedTypes.contains(.tiff), "takes no drop")
            field.paste(nil)
            for _ in 0..<20 where tab.setup!.attachments.isEmpty { settle() }
            precondition(tab.setup!.attachments.count == 1 && tab.setup!.prompt.isEmpty, "pasted no file")
            tab.setup!.selectAgent(.copilot)
            settle()
            // Not pasted here: a plain paste reads the user's clipboard.
            precondition(!field.registeredDraggedTypes.contains(.tiff) && field.onFiles == nil)
            tab.setup!.attachments = []
            tab.setup!.selectAgent(a)
            settle()
            field.insertText("use $rev", replacementRange: field.selectedRange())
            settle()
            NSApplication.shared.sendEvent(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                context: nil, characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36)!)
            settle()
            precondition(tab.setup!.prompt == "use $review " && tab.setup!.skills == [first] && !tab.chat.started, tab.setup!.prompt)
        }

        // A closed tab comes back with its choice, which is never written to disk.
        for isNew in [true, false] {
            let tab = isNew ? newTab() : oldTab()
            if isNew { (tab.setup!.prompt, tab.setup!.skills) = ("$review this", [second]) } else { (tab.chatDraft, tab.chatSkills) = ("$review this", [second]) }
            store.add(tab)
            store.save()
            let saved = try! String(contentsOf: folder.appendingPathComponent("drafts.json"), encoding: .utf8)
            precondition(saved.contains("$review this") && !saved.contains("a-very-long-folder-name"))
            store.close(tab)
            controller.reopenTab()
            let back = store.selected!
            precondition(back !== tab && (isNew ? back.setup!.prompt : back.chatDraft) == "$review this")
            precondition((isNew ? back.setup!.skills : back.chatSkills) == [second], "reopened without its skill")
            store.close(back)
        }

        /// The turn that Codex received last, as AgentPier wrote it.
        func input() -> [NSDictionary] { received("turn/start").last!["input"] as! [NSDictionary] }
        func parts(_ text: String, _ skills: [Skill], _ image: Attachment? = nil) -> [NSDictionary] {
            [["type": "text", "text": text]] + skills.map { ["type": "skill", "name": $0.name, "path": $0.path] }
                + (image.map { [["type": "localImage", "path": $0.path]] } ?? [])
        }
        /// As the button does.
        func send(_ tab: Session) {
            precondition(tab.chat.send(Draft(text: tab.chatDraft, attachments: tab.chatAttachments, skills: tab.chatSkills)))
            (tab.chatDraft, tab.chatAttachments, tab.chatSkills) = ("", [], [])
        }
        func write(_ tab: Session, _ text: String, _ skills: [Skill], _ image: Attachment? = nil) {
            (tab.chatDraft, tab.chatSkills, tab.chatAttachments) = (text, skills, image.map { [$0] } ?? [])
        }

        // The first message of a chat holds the text, the second path and the image, once.
        set("ok")
        var tab = newTab(), setup = tab.setup!
        (setup.prompt, setup.skills, setup.attachments) = ("$review this", [second], [image])
        setup.start()
        wait { tab.locked && !tab.busy }
        precondition(received("turn/start").count == 1 && input() == parts("$review this", [second], image))
        precondition(setup.prompt.isEmpty && setup.skills.isEmpty && tab.chat.items.map(\.text) == ["$review this", "Done"])
        // A later one holds all its text, each named skill once, the file and the image.
        let whole3 = "Use $review then $plum:water on @File.swift, then $review again"
        write(tab, whole3, [second, all[0].skill!], image)
        send(tab)
        wait { !tab.busy }
        precondition(received("turn/start").count == 2 && input() == parts(whole3, [second, all[0].skill!], image))
        // A removed name, a longer one and a name inside another word send none.
        for (edited, sent) in [("then $plum:water", [all[0].skill!]), ("$review-agent $review.md", []), ("$5, a@b.com, https://x.dev/$review", [])] {
            write(tab, edited, [second, all[0].skill!])
            send(tab)
            wait { !tab.busy }
            precondition(input() == parts(edited, sent), edited)
        }
        // A typed or pasted name without a choice sends none.
        write(tab, "$review this", [])
        send(tab)
        wait { !tab.busy }
        precondition(input() == parts("$review this", []))
        // An earlier message from the arrow keys is typed text.
        write(tab, "", [second])
        _ = tab.recall(earlier: true)
        precondition(tab.chatDraft == "$review this" && tab.chatSkills.isEmpty)
        stop(tab)

        // Another account or folder.
        for change in ["account", "folder"] {
            set("ok")
            tab = newTab()
            setup = tab.setup!
            (setup.prompt, setup.skills) = ("$review $plum:water", [second, all[0].skill!])
            setup.selectAgent(a)
            setup.selectProject(project)
            precondition(setup.skills.count == 2) // Nothing changed.
            if change == "account" { setup.selectAgent(b); setup.selectPermission(.askForApproval) } else { setup.selectProject(other) }
            precondition(setup.prompt == "$review $plum:water" && setup.skills.isEmpty)
            setup.start()
            wait { tab.locked && !tab.busy }
            precondition(input() == parts("$review $plum:water", []), change)
            stop(tab)
        }

        // Each level is asked for as without a skill.
        for level in PermissionMode.offered(for: .codex) {
            let turns = [[], [second]].map { skills -> NSDictionary in
                set("ok")
                let tab = oldTab()
                precondition(tab.chat.send("one"))
                wait { !tab.busy }
                tab.chat.setPermission(level)
                write(tab, "$review this", skills)
                send(tab)
                wait { !tab.busy }
                precondition(tab.chat.permission == level && input() == parts("$review this", skills))
                let turn = received("turn/start").last!.filter { !["input", "clientUserMessageId"].contains($0.key) }
                stop(tab)
                return turn as NSDictionary
            }
            precondition(turns[0] == turns[1] && (turns[0]["sandboxPolicy"] == nil) == (level == .askForApproval))
        }

        // Every way back: refused, stopped before Codex took it, ended early,
        // not started, and a conversation that is gone.
        for way in ["refuse", "hang", "early", "dead", "gone"] {
            set(way)
            tab = oldTab()
            write(tab, "$review $plum:water", [second, all[0].skill!], image)
            send(tab)
            if way == "hang" {
                wait { !received("turn/start").isEmpty }
                tab.chat.interrupt()
            }
            wait { !tab.busy }
            precondition(tab.chatDraft == "$review $plum:water" && tab.chatAttachments == [image] && tab.chatSkills == [second, all[0].skill!], way)
            wait { way == "refuse" || way == "early" || !running() }
            set("ok")
            if way == "gone" {
                precondition(tab.chat.ended)
                store.add(tab)
                controller.newChat(from: tab)
                let new = store.selected!
                precondition(new !== tab && tab.chatSkills.isEmpty && new.setup!.skills == [second, all[0].skill!])
                new.setup!.start()
                wait { new.locked && !new.busy }
                precondition(input() == parts("$review $plum:water", [second, all[0].skill!], image))
                stop(new)
            } else {
                send(tab)
                wait { !tab.busy }
                precondition(input() == parts("$review $plum:water", [second, all[0].skill!], image), way)
            }
            stop(tab)
        }
        // A new chat whose program does not run, with text typed since.
        set("dead")
        tab = newTab()
        setup = tab.setup!
        (setup.prompt, setup.skills, setup.attachments) = ("$review this", [second], [image])
        setup.start()
        wait { tab.locked && !tab.busy && !running() }
        precondition(tab.chatDraft == "$review this" && tab.chatAttachments == [image] && tab.chatSkills == [second])
        stop(tab)
        setup.startFailed("reason", Draft(text: "$review this", skills: [second]))
        precondition(setup.prompt == "$review this" && setup.skills == [second])

        // Two waiting messages come back at once, or one after the other. A third is being written.
        for way in ["dead", "hang"] {
            set(way)
            tab = oldTab()
            write(tab, "$review one", [second])
            send(tab)
            write(tab, "$plum:water two", [all[0].skill!])
            send(tab)
            write(tab, "$review three", [first])
            if way == "hang" {
                wait { !received("turn/start").isEmpty }
                tab.chat.interrupt()
            }
            wait { !tab.busy && !running() }
            let whole = "$review one\n\n$plum:water two\n\n$review three"
            precondition(tab.chatDraft == whole && tab.chatSkills == [all[0].skill!, first], "\(way) \(tab.chatSkills)")
            set("ok")
            send(tab)
            wait { !tab.busy }
            precondition(received("turn/start").count == 1 && input() == parts(whole, [all[0].skill!, first]))
            stop(tab)
        }
    }
}
