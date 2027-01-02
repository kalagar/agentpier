import AppKit
import SwiftUI
import os

extension SessionHistory {
    /// The arrow keys in a chat's empty message box, without and with its view.
    @MainActor
    static func checkRecall() {
        let folder = FileManager.default.temporaryDirectory
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let agent = AgentID.fallback
        func tab(_ items: [ChatItem], in project: Project) -> (Session, Fake) {
            let fake = Fake()
            let chat = DeferredChat(restoring: "c1", agent: agent, project: project) { _ in fake }
            chat.restored(Loaded(items: items))
            return (
                Session(
                    id: UUID(), agent: agent, project: project, preference: LaunchPreference(),
                    chat: chat), fake
            )
        }
        func user(_ text: String) -> ChatItem { ChatItem(kind: .user, text: text) }
        let long = "Fix this:\n\n```\n\tlet a = \"👩🏻‍💻\"\n```\n– done"
        let items = [
            user("same"), ChatItem(kind: .assistant, text: "no"), user("same"),
            ChatItem(kind: .tool, text: "", toolName: "Bash"),
            ChatItem(kind: .user, text: "No answer", isAnswer: true), user(long),
            ChatItem(kind: .notice, text: "no"),
        ]

        var (session, fake) = tab(items, in: project)
        precondition(session.recall(earlier: false) == .stay && session.chatDraft.isEmpty)
        // To the oldest and back; the same text twice counts twice.
        precondition(
            (0..<4).map { _ in session.recall(earlier: true) } == [
                .show(long), .show("same"), .show("same"), .stay,
            ])
        precondition(session.recalled == items[0].id)
        precondition(
            (0..<4).map { _ in session.recall(earlier: false) } == [
                .show("same"), .show(long), .show(""), .stay,
            ])
        precondition(session.recalled == nil && session.recall(earlier: true) == .show(long))
        // A message from the running agent comes after those from before.
        precondition(session.chat.send("go"))
        fake.items = [user("go")]
        precondition(session.recall(earlier: false) == .show("go"))
        // The agent did not take it, so it is the user's text again.
        fake.items = []
        precondition(session.recall(earlier: true) == .moveCursor && session.chatDraft == "go")
        // Changed, also back to what it was, and only spaces.
        session.chatDraft = ""
        precondition(session.recall(earlier: true) == .show(long))
        session.chatDraft += "x"
        session.chatDraft = long
        for text in [long, " "] {
            session.chatDraft = text
            precondition(
                [true, false].allSatisfy { session.recall(earlier: $0) == .moveCursor }
                    && session.chatDraft == text)
        }
        // A suggestion does not come back.
        session.chatDraft = ""
        session.suggestion = "idea"
        precondition(
            session.recall(earlier: true) == .show(long)
                && session.recall(earlier: false) == .show("") && session.suggestion == nil)

        // A recalled message that comes back is not doubled; other text stays.
        (session, fake) = tab([user("old")], in: project)
        precondition(session.chat.send("one"))
        fake.items = [user("one"), user("two")]
        precondition(session.recall(earlier: true) == .show("two"))
        fake.onReturned?(["one", "two"], true)
        precondition(session.chatDraft == "one\n\ntwo" && session.recalled == nil)
        session.chatDraft = ""
        precondition(session.recall(earlier: true) == .show("two"))
        fake.onResumeFailed?(ResumeFailure(reason: "gone", unsent: "one\n\ntwo"))
        precondition(session.chatDraft == "one\n\ntwo")
        fake.items = []
        session.chatDraft = ""
        precondition(session.recall(earlier: true) == .show("old"))
        fake.onReturned?(["older"], true)
        precondition(session.chatDraft == "older\n\nold")
        // A skipped question of Codex is no message, also after a restart.
        let skipped = parseCodex([
            "turns": [
                [
                    "items": ["go", "No answer"].map {
                        ["type": "userMessage", "content": [["type": "text", "text": $0]]]
                    }
                ]
            ]
        ])
        precondition(skipped.items.map(\.isAnswer) == [false, true])

        // A refused message was not sent.
        (session, fake) = tab(
            [user("old")], in: Project(path: "/nonexistent/a", lastOpened: nil, isFavorite: false))
        precondition(!session.chat.send("refused") && session.recall(earlier: true) == .show("old"))
        (session, fake) = tab([], in: project)
        precondition(session.recall(earlier: true) == .stay)

        // The view, with keys as the window gets them.
        (session, fake) = tab([user("/cost"), user("one"), user("a\nb\nc")], in: project)
        struct Host: View {
            let session: Session
            var body: some View {
                ChatView(
                    chat: session.chat, agent: session.agent, directory: "/nonexistent",
                    draft: Bindable(session).chatDraft,
                    attachments: Bindable(session).chatAttachments,
                    skills: Bindable(session).chatSkills,
                    suggestion: Bindable(session).suggestion, recalled: session.recalled != nil,
                    onArrow: session.recall,
                    onAttach: session.attach, onNewChat: {})
            }
        }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 500), styleMask: .titled,
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: Host(session: session))
        func settle() { RunLoop.main.run(until: .now + 0.03) }
        var field: PromptTextView { window.firstResponder as! PromptTextView }
        for _ in 0..<100 where !(window.firstResponder is PromptTextView) { settle() }
        func press(_ code: UInt16, _ text: String, _ flags: NSEvent.ModifierFlags = []) {
            window.sendEvent(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                    windowNumber: window.windowNumber,
                    context: nil, characters: text, charactersIgnoringModifiers: text,
                    isARepeat: false, keyCode: code)!)
            settle()
            precondition(field.string == session.chatDraft || field.hasMarkedText())
        }
        func up(_ flags: NSEvent.ModifierFlags = []) {
            press(126, "\u{F700}", flags.union([.function, .numericPad]))
        }
        func down() { press(125, "\u{F701}", [.function, .numericPad]) }
        func left() { press(123, "\u{F702}", [.function, .numericPad]) }
        var cursor: NSRange { field.selectedRange() }

        // A click in the chat puts the cursor back in the message box; a drag does not.
        func click(dragged: CGFloat = 0) {
            for (type, x) in [(NSEvent.EventType.leftMouseDown, 300), (.leftMouseUp, 300 + dragged)] {
                NSApplication.shared.sendEvent(NSEvent.mouseEvent(
                    with: type, location: NSPoint(x: x, y: 300), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
            }
            for _ in 0..<5 { settle() }
        }
        window.makeFirstResponder(nil)
        click(dragged: 40)
        precondition(!(window.firstResponder is PromptTextView))
        click()
        precondition(window.firstResponder is PromptTextView)

        up()
        precondition(
            session.chatDraft == "a\nb\nc" && cursor == NSRange(location: 5, length: 0)
                && !session.chat.started)
        left()  // The cursor alone changes nothing.
        up()
        precondition(session.chatDraft == "one")
        // One Undo goes back to before the recall, and Redo returns.
        field.undoManager!.undo()
        precondition(session.chatDraft.isEmpty && field.string.isEmpty && session.recalled == nil)
        field.undoManager!.redo()
        precondition(session.chatDraft == "one" && field.string == "one")
        field.undoManager!.undo()
        for _ in 0..<3 { up() }
        precondition(session.chatDraft == "/cost")
        for _ in 0..<3 { down() }
        precondition(session.chatDraft.isEmpty)
        // Own text: only the cursor moves. Undo takes the typing back first.
        up()
        press(7, "x")
        precondition(session.chatDraft == "a\nb\ncx" && session.recalled == nil)
        up()
        precondition(session.chatDraft == "a\nb\ncx" && cursor.location == 3)
        field.undoManager!.undo()
        precondition(session.chatDraft == "a\nb\nc")
        field.undoManager!.undo()
        precondition(session.chatDraft.isEmpty)
        // With Shift, Option and Command the text view's own commands run.
        up()
        up(.shift)
        precondition(session.chatDraft == "a\nb\nc" && cursor.length > 0)
        up(.command)
        precondition(session.chatDraft == "a\nb\nc" && cursor == NSRange(location: 0, length: 0))
        // Return sends; Option- and Command-Return are a new line; Tab takes a suggestion.
        press(36, "\r")
        precondition(
            session.chatDraft.isEmpty && session.chat.started && !field.undoManager!.canUndo)
        session.suggestion = "idea"
        settle()
        press(48, "\t")
        precondition(
            session.chatDraft == "idea" && session.suggestion == nil && cursor.location == 4)
        press(36, "\r", .option)
        precondition(session.chatDraft == "idea\n")
        func commandReturn(_ code: UInt16 = 36, _ flags: NSEvent.ModifierFlags = .command) {
            precondition(window.performKeyEquivalent(with: NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: "\r",
                charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: code)!))
            settle()
        }
        let sent = session.chat.items.count
        commandReturn()
        commandReturn(76, [.command, .numericPad])
        precondition(session.chatDraft == "idea\n\n\n" && session.chat.items.count == sent)
        // More lines than fit: the last one, with the cursor, is in view.
        session.chatDraft = (0..<40).map(String.init).joined(separator: "\n")
        for _ in 0..<5 { settle() }
        precondition(
            field.visibleRect.minY > 0 && abs(field.visibleRect.maxY - field.frame.maxY) < 2)
        // A narrower window breaks the lines anew, and the box grows with them.
        let tall = field.enclosingScrollView!.frame.height
        session.chatDraft = String(repeating: "word ", count: 30)
        for _ in 0..<100 where field.enclosingScrollView!.frame.height == tall { settle() }
        let before = field.enclosingScrollView!.frame.height
        window.setContentSize(NSSize(width: 300, height: 500))
        for _ in 0..<5 { settle() }
        precondition(field.enclosingScrollView!.frame.height > before)
        // An unfinished accent removes a suggestion, and the arrows leave it alone.
        session.chatDraft = ""
        session.suggestion = "idea"
        settle()
        field.setMarkedText(
            "´", selectedRange: NSRange(location: 1, length: 0),
            replacementRange: NSRange(location: NSNotFound, length: 0))
        settle()
        precondition(session.suggestion == nil && field.hasMarkedText())
        session.suggestion = "late"
        settle()
        up()
        precondition(session.suggestion == nil && session.recalled == nil)

        // The prompt field of the launcher and of a new chat: the arrows only
        // move the cursor, Command-Return is a new line, and Return starts.
        final class Text { var value = ""; var starts = 0 }
        let text = Text()
        window.contentView = NSHostingView(
            rootView: PromptEditor(
                text: Binding {
                    text.value
                } set: {
                    text.value = $0
                }, height: .constant(80), isFocused: .constant(true), scale: 1, accent: .white,
                focusToken: 0, onSubmit: { text.starts += 1 }, onCancel: {}))
        window.makeFirstResponder(nil)
        for _ in 0..<100 where !(window.firstResponder is PromptTextView) { settle() }
        session.chatDraft = ""
        up()
        session.chatDraft = "x"
        press(7, "x")
        session.chatDraft = "x\n"
        commandReturn()
        session.chatDraft = "x\nx"
        press(7, "x")
        precondition(text.value == "x\nx" && text.starts == 0)
        up()
        precondition(text.value == "x\nx" && cursor.location == 1)
        down()
        precondition(text.value == "x\nx" && cursor.location == 3)
        press(36, "\r")
        precondition(text.value == "x\nx" && text.starts == 1)
        press(36, "\r", .shift)
        precondition(text.value == "x\nx" && text.starts == 2)
        // A tab can be off-window by the time TinyASR returns its text.
        let dictated = window.firstResponder as! PromptTextView
        let editor = dictated.delegate as! PromptEditor.Coordinator
        let host = window.contentView
        window.contentView = nil
        withExtendedLifetime(host) {
            precondition(dictated.window == nil)
            dictated.isEditable = false
            dictated.setSelectedRange(NSRange(location: 1, length: 0))
            precondition(editor.insertDictation("سلام", send: true))
            precondition(text.value == "xسلام\nx" && text.starts == 3)
            // Live words change in place, around what the user types meanwhile.
            text.value = "Note: "
            editor.load(text.value, into: dictated)
            dictated.setSelectedRange(NSRange(location: 6, length: 0))
            editor.beginDictation()
            editor.showDictation("hel")
            editor.showDictation("hello wor")
            precondition(text.value == "Note: hello wor" && dictated.selectedRange().location == 15)
            dictated.textStorage!.replaceCharacters(in: NSRange(location: 0, length: 0), with: "A ")
            dictated.textStorage!.replaceCharacters(in: NSRange(location: 17, length: 0), with: " end")
            dictated.setSelectedRange(NSRange(location: 2, length: 0))
            editor.showDictation("hello world")
            precondition(text.value == "A Note: hello world end")
            precondition(editor.insertDictation("Hello, world.", send: false))
            precondition(text.value == "A Note: Hello, world. end" && dictated.selectedRange().location == 2)
            // A failure leaves the earlier draft.
            editor.beginDictation()
            editor.showDictation("gone")
            editor.endDictation()
            precondition(text.value == "A Note: Hello, world. end" && text.starts == 3)
            // A draft rewritten from outside keeps the live words in their place.
            text.value = ""
            editor.load(text.value, into: dictated)
            editor.beginDictation()
            editor.showDictation("سلام 👋")
            editor.load("Returned\n\nسلام 👋", into: dictated)
            editor.showDictation("سلام 👋 Swift")
            precondition(editor.insertDictation("سلام، Swift.", send: false))
            precondition(text.value == "Returned\n\nسلام، Swift.")
        }
        window.close()

        // The launcher's window and a new chat tab have shortcuts of their own,
        // which must leave Command-Return to the message box.
        for newChat in [false, true] {
            let model = ComposerModel(agent: nil)
            let launcher = ComposerWindow(model: model)
            let window: NSWindow = newChat
                ? NSWindow(contentRect: launcher.frame, styleMask: .titled, backing: .buffered, defer: false)
                : launcher
            window.isReleasedWhenClosed = false
            window.contentView = newChat
                ? NSHostingView(rootView: NewSessionView(setup: model))
                : NSHostingView(rootView: ComposerView(model: model))
            defer { window.close() }
            for _ in 0..<100 where !(window.firstResponder is PromptTextView) { settle() }
            let field = window.firstResponder as! PromptTextView
            field.insertText("x", replacementRange: field.selectedRange())
            settle()
            precondition(window.performKeyEquivalent(with: NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: "\r",
                charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36)!))
            settle()
            precondition(model.prompt == "x\n", "Command-Return, \(newChat ? "new chat" : "launcher"): \(model.prompt.debugDescription)")
        }
    }

}
