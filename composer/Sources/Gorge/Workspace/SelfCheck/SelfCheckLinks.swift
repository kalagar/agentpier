import AppKit
import SwiftUI

extension SessionHistory {
    /// A link pasted onto selected words: in the box, on the clipboard and in the message.
    @MainActor
    static func checkLinks() {
        checkLinkMarkdown()
        checkLinkBox()
    }

    private static func checkLinkMarkdown() {
        func link(_ location: Int, _ length: Int, _ address: String) -> MessageLinks.Link {
            .init(range: NSRange(location: location, length: length), address: address)
        }
        // Only one web address, and it leads where the pasted one did.
        precondition(MessageLinks.address(" https://a.dev/x?q=1&r=(2)#s\n") == "https://a.dev/x?q=1&r=(2)#s")
        precondition(MessageLinks.address("HTTP://a.dev") == "HTTP://a.dev")
        precondition(MessageLinks.address("https://a.dev/a)b(<c>") == "https://a.dev/a%29b%28%3Cc%3E")
        for other in ["a.dev", "ftp://a.dev", "mailto:a@b.dev", "https://", "https://a.dev https://b.dev", "see https://a.dev", ""] {
            precondition(MessageLinks.address(other) == nil, other)
        }

        // Words come back as they were, also with brackets, backslashes and backticks.
        for words in ["docs", "a [1] b", "a]b[", #"C:\new"#, "`a[0]` first", "one ` tick", "👩🏻‍💻 سلام"] {
            let text = "see \(words)!", written = MessageLinks.write(text, [link(4, words.utf16.count, "https://a.dev/(x)")])
            let read = MessageLinks.read(written)
            precondition(read.text == text && read.links == [link(4, words.utf16.count, "https://a.dev/(x)")], written)
        }
        precondition(MessageLinks.write("see docs", [link(4, 4, "https://a.dev")]) == "see [docs](https://a.dev)")
        precondition(MessageLinks.write("a [x]", [link(2, 3, "https://a.dev")]) == #"a [\[x\]](https://a.dev)"#)
        // "!" stays a "!", and a link over two lines is one for each.
        let bang = MessageLinks.write("Look!here", [link(5, 4, "https://a.dev")])
        precondition(bang == #"Look\![here](https://a.dev)"# && MessageLinks.read(bang).text == "Look!here", bang)
        precondition(MessageLinks.write("ab\ncd", [link(0, 5, "https://a.dev")]) == "[ab](https://a.dev)\n[cd](https://a.dev)")
        precondition(MessageLinks.write("a  b", [link(1, 2, "https://a.dev")]) == "a  b")

        // Typed ones count too; code, images and other addresses stay as typed.
        let typed = "**x** [one](https://a.dev) `[two](https://b.dev)` ![three](https://c.dev) [four](file:///x)"
        precondition(MessageLinks.read(typed).text == "**x** one `[two](https://b.dev)` ![three](https://c.dev) [four](file:///x)")
        precondition(MessageLinks.read(typed).links == [link(6, 3, "https://a.dev")])
        for code in ["```\n[a](https://a.dev)\n```", "~~~swift\n[a](https://a.dev)", "text\n\n    [a](https://a.dev)",
                     "``[a](https://a.dev)``", #"\[a](https://a.dev)"#, "[a](https://a.dev b)"] {
            precondition(MessageLinks.read(code).links.isEmpty && MessageLinks.read(code).text == code, code)
        }
        for prose in ["- item\n\n    [a](https://a.dev)", "`open\n\n[a](https://a.dev)", "```\nx\n```\n[a](https://a.dev)"] {
            precondition(MessageLinks.read(prose).links.count == 1, prose)
        }
    }

    @MainActor
    private static func checkLinkBox() {
        final class Draft { var text = "" }
        let draft = Draft()
        func editor() -> PromptEditor {
            PromptEditor(text: Binding { draft.text } set: { draft.text = $0 }, height: .constant(80), isFocused: .constant(true),
                         scale: 1, accent: .white, focusToken: 0, onSubmit: {}, onCancel: {},
                         chat: .init(label: "Links", onReturn: {}, onEscape: {}, completion: { nil },
                                     onArrow: { _ in .moveCursor }, composing: .constant(false)))
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 200), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        func settle() { RunLoop.main.run(until: .now + 0.05) }
        var field: PromptTextView!
        let clipboard = NSPasteboard.withUniqueName()
        defer { clipboard.releaseGlobally() }
        /// As after a switch of tabs: a new box for the same draft.
        func show() {
            window.contentView = NSHostingView(rootView: editor())
            window.makeFirstResponder(nil)
            for _ in 0..<100 where !(window.firstResponder is PromptTextView && window.firstResponder !== field) { settle() }
            field = window.firstResponder as? PromptTextView
            field.clipboard = clipboard
        }
        func select(_ words: String) {
            field.setSelectedRange((field.string as NSString).range(of: words))
        }
        func cursor(after words: String) {
            field.setSelectedRange(NSRange(location: (field.string as NSString).range(of: words).upperBound, length: 0))
        }
        func type(_ text: String) {
            field.insertText(text, replacementRange: field.selectedRange())
            settle()
        }
        func paste(_ text: String) {
            clipboard.clearContents()
            clipboard.setString(text, forType: .string)
            // Never a plain paste here: it reads the user's clipboard.
            precondition(field.makeLink(), "no link from \(text)")
            settle()
        }
        func undo() {
            field.undoManager!.undo()
            settle()
        }

        show()
        type("read the docs now")
        select("the docs")
        paste("https://a.dev")
        precondition(field.string == "read the docs now" && draft.text == "read [the docs](https://a.dev) now", draft.text)
        let shown = field.textStorage!.attributes(at: 5, effectiveRange: nil)
        precondition(shown[.underlineStyle] != nil && shown[.toolTip] as? String == "https://a.dev")
        precondition(field.textStorage!.attribute(.underlineStyle, at: 0, effectiveRange: nil) == nil)
        undo()
        precondition(field.string == "read the docs now" && draft.text == "read the docs now", draft.text)
        field.undoManager!.redo()
        settle()
        precondition(draft.text == "read [the docs](https://a.dev) now", draft.text)

        // Inside the link stays in it; after and before it is plain.
        cursor(after: "the")
        type(" new")
        precondition(draft.text == "read [the new docs](https://a.dev) now", draft.text)
        cursor(after: "docs")
        type("!")
        cursor(after: "read ")
        type("all ")
        precondition(draft.text == "read all [the new docs](https://a.dev)! now", draft.text)
        select("docs")
        type("guide")
        precondition(draft.text == "read all [the new guide](https://a.dev)! now", draft.text)

        // A part of a link gives the whole link the new address.
        select("new")
        paste("https://b.dev/?q=(1)#x")
        precondition(draft.text == "read all [the new guide](https://b.dev/?q=(1)#x)! now", draft.text)

        // Copy takes the address along, also of a part.
        func copied(_ words: String) -> String? {
            select(words)
            clipboard.clearContents()
            // The types of a real Command-C.
            precondition(field.writeSelection(to: clipboard, types: field.writablePasteboardTypes))
            return clipboard.string(forType: .string)
        }
        precondition(copied("all the new guide!") == "all [the new guide](https://b.dev/?q=(1)#x)!")
        precondition(copied("new") == "[new](https://b.dev/?q=(1)#x)" && copied("now") == "now")

        // Cutting and pasting a link, and internal dragging, use a rich private
        // pasteboard type so that the Markdown is not left as visible text.
        func moveLink(_ insert: () -> Void) {
            select("new")
            clipboard.clearContents()
            precondition(field.writeSelection(to: clipboard, types: field.writablePasteboardTypes))
            field.insertText("", replacementRange: field.selectedRange())
            settle()
            insert()
            settle()
            precondition(field.string == "read all the new guide! now" && draft.text == "read all [the new guide](https://b.dev/?q=(1)#x)! now",
                         field.string + " / " + draft.text)
            let moved = (field.string as NSString).range(of: "new")
            precondition(field.textStorage!.attribute(.boxLink, at: moved.location, effectiveRange: nil) != nil)
        }
        moveLink { field.paste(nil) }
        moveLink { precondition(field.readSelection(from: clipboard)) }

        // A new box shows the draft's link as a link, and keeps it.
        show()
        precondition(field.string == "read all the new guide! now", field.string)
        cursor(after: "now")
        type(".")
        precondition(draft.text == "read all [the new guide](https://b.dev/?q=(1)#x)! now.", draft.text)
        // So does a box that is given an earlier message.
        draft.text = "[back](https://c.dev) again"
        window.contentView = NSHostingView(rootView: editor())
        show()
        precondition(field.string == "back again" && field.textStorage!.attribute(.boxLink, at: 0, effectiveRange: nil) != nil)

        // A raw link before the words is longer in the box than where it leads.
        draft.text = ""
        show()
        type("[a](https://a.dev/a/long/path) see docs")
        select("docs")
        paste("https://b.dev")
        precondition(draft.text == "[a](https://a.dev/a/long/path) see [docs](https://b.dev)", draft.text)

        // Typed straight over the words that just became a link.
        draft.text = ""
        show()
        type("see docs")
        select("docs")
        paste("https://a.dev")
        let kept = field.selectedRange()
        type("guide")
        precondition(draft.text == (kept.length > 0 ? "see [guide](https://a.dev)" : "see [docs](https://a.dev)guide"), "\(kept) \(draft.text)")

        // Every other paste makes no link and changes nothing; `paste` then
        // pastes as before. That is not called here: it reads the user's clipboard.
        func makesNoLink(_ text: String, _ pasted: String, _ choose: () -> Void) {
            draft.text = ""
            show()
            type(text)
            choose()
            clipboard.clearContents()
            clipboard.setString(pasted, forType: .string)
            precondition(!field.makeLink() && draft.text == text, "\(pasted) onto \(text)")
        }
        makesNoLink("one two", "https://a.dev") { cursor(after: "one") }
        makesNoLink("one two", "**stars**") { select("two") }
        makesNoLink("one\ntwo", "https://a.dev") { field.selectAll(nil) }
        makesNoLink("one two", "https://a.dev") { select(" ") }
        makesNoLink("run `ls here` now", "https://a.dev") { select("here") }
    }
}
