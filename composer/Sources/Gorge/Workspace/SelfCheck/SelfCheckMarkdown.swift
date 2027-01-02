import AppKit
import SwiftUI

/// The parts of the self-check for formatted answers.
extension SessionHistory {
    /// One line for each part, with what makes it different from normal text.
    private static func outline(_ text: String) -> [String] {
        func inline(_ spans: [Markdown.Span]) -> String {
            spans.map { span in
                let marks = [span.bold ? "b" : "", span.italic ? "i" : "", span.struck ? "s" : "", span.code ? "c" : "", span.link.map { "→\($0)" } ?? ""].joined()
                return marks.isEmpty ? span.text : "<\(marks)|\(span.text)>"
            }.joined()
        }
        return Markdown.Reader().blocks(text).flatMap { block -> [String] in
            switch block {
            case .text(let paragraphs):
                return paragraphs.map { item in
                    var kind = item.heading > 0 ? "h\(item.heading) " : item.quoted ? "quote " : ""
                    if item.indent > 0 { kind += "+\(Int(item.indent)) " }
                    switch item.marker {
                    case .bullet: kind += "• "
                    case .number(let number): kind += "\(number). "
                    case nil: break
                    }
                    if let done = item.done { kind += done ? "done " : "open " }
                    return kind + inline(item.spans)
                }
            case .code(let language, let text, let indent): return ["code \(language) \(Int(indent)) \(text)"]
            case .table(let table, _): return ["table " + table.columns.map { "\($0)" }.joined(separator: " ")] + table.rows.map { $0.map(inline).joined(separator: " | ") }
            case .divider: return ["divider"]
            }
        }
    }

    static func checkMarkdown() {
        func expect(_ text: String, _ parts: [String], line: UInt = #line) {
            let found = outline(text)
            precondition(found == parts, "\(found)", line: line)
        }
        expect("# One\n## Two\n### Three\n\nA **b** *i* `c` [l](https://a.b/c).\nNext\n\nEnd\n\n> said\n\n---",
               ["h1 One", "h2 Two", "h3 Three", "A <b|b> <i|i> <c|c> <→https://a.b/c|l>.\nNext", "End", "quote +20 said", "divider"])
        // Lists.
        expect("Do:\n- a\n- b\n\n3. c\n4. d\n\n   more\n   - e\n     - f\n\n5. g\n\nEnd",
               ["Do:", "• a", "• b", "3. c", "4. d", "+26 more", "+26 • e", "+46 • f", "5. g", "End"])
        expect("1. [x] a `b`\n2. [X] c\n3. [ ] d\n- [ ] e\n- [y] f\n- [x]g\n- `[x]` h",
               ["1. done a <c|b>", "2. done c", "3. open d", "• open e", "• [y] f", "• [x]g", "• <c|[x]> h"])
        // A long one is read in pieces.
        expect((0..<300).map { "- item \($0)\n  - sub" }.joined(separator: "\n"), (0..<300).flatMap { ["• item \($0)", "+20 • sub"] })
        // Code in a list, also with an empty line and after an item without text.
        expect("- a\n  ```swift\n  let b = 1\n\n    c\n  ```\n- d\n-\n  ```\n  e\n  ```", ["• a", "code swift 20 let b = 1\n\n  c", "• d", "• ", "code  20 e"])
        // Tables, with a short row and empty cells.
        expect("| A | B | C |\n|:--|:-:|--:|\n| 1 | **b** |\n| | | |\n| `x` | | 3 |\n\nEnd",
               ["table left center right", "A | B | C", "1 | <b|b> | ", " |  | ", "<c|x> |  | 3", "End"])
        // Code: no language, one without colours, and fences inside of code.
        expect("```\na\n```\n```Rust ignore\nfn b() {}\n```\n````md\n```\nc\n```\n````\n~~~\nd\n\n\n```",
               ["code  0 a", "code Rust 0 fn b() {}", "code md 0 ```\nc\n```", "code  0 d\n\n\n```"])
        precondition(CodeSyntax.named("Rust") == nil && CodeSyntax.named("tsx")?.name == "TypeScript")
        // Only web links; an image is a link.
        expect("[a](file:///etc/hosts) [b](ssh://example.com) [c](src/app.ts) [d](javascript:x) me@x.de https://e.f/g\n![chart](http://localhost:8099/x.png) ![](https://h.i/j.png)",
               ["a b c d me@x.de <→https://e.f/g|https://e.f/g>\n<→http://localhost:8099/x.png|chart> <→https://h.i/j.png|https://h.i/j.png>"])
        // A link that is defined at the end.
        expect("See [a][1].\n\nMore\n\n[1]: https://b.c", ["See <→https://b.c|a>.", "More"])
        // What cannot be formatted stays as written.
        expect("A <b>raw</b> **open[^1]\n\n<div>\nx\n</div>\n\n[^1]: Note\n\n**ok**\n\n[Hint]: this",
               ["A <b>raw</b> **open[^1]", "<div>\nx\n</div>", "[^1]: Note", "<b|ok>", "[Hint]: this"])
        // Lines that look like the definition of a link are text, unless one is used.
        expect("Files:\n- [src/a.ts]: deleted\n- c\n\n1. [P1]: Fix\n\n> [note]: important\n> b\n\n- [Docs]: https://a.b/c\n\n[API]: https://d.e/f",
               ["Files:", "• [src/a.ts]: deleted", "• c", "1. [P1]: Fix", "quote +20 [note]: important\nb", "• [Docs]: <→https://a.b/c|https://a.b/c>", "[API]: <→https://d.e/f|https://d.e/f>"])
        expect("See [1] and more.\n\nAlso [1].\n\n[1]: https://a.b/c - The title",
               ["See [1] and more.", "Also [1].", "[1]: <→https://a.b/c|https://a.b/c> - The title"])
        expect("[a][b]\n\n[B]: <https://c.d> \"Title\"", ["<→https://c.d|a>"])
        expect("a\r\n\r\n```\r\nb\r\nc\r\n```\r\n", ["a", "code  0 b\nc"])
        expect("", [])
        _ = outline(String(repeating: "> ", count: 2000) + "deep")

        // Cut after every character, as while it is written. The same reader goes on, as in the chat.
        let answer = "## Plan\n\nIntro **bold** text:\n- one\n  1. two\n- [x] three\n\n| Case | Risk |\n|---|--:|\n| burst | `low` |\n\nThen\n\n```swift\nlet a = \"b\" // c\n\nfunc d() {}\n```\nEnd 👩🏻‍💻 ü"
        func words(_ text: String) -> [String] { text.split { !$0.isLetter }.map(String.init) }
        let reader = Markdown.Reader()
        for end in answer.indices.map({ answer.index(after: $0) }) {
            let part = String(answer[..<end]), blocks = reader.blocks(part)
            precondition(blocks == Markdown.Reader().blocks(part))
            var shown = ""
            for block in blocks {
                switch block {
                case .text(let paragraphs): shown += paragraphs.map { ($0.done == true ? "x " : "") + $0.text + "\n" }.joined()
                case .code(let language, let text, _): shown += "\(language)\n\(text)\n"
                case .table(let table, _): shown += table.rows.flatMap { $0 }.map { $0.map(\.text).joined() + "\n" }.joined()
                case .divider: break
                }
            }
            precondition(words(shown) == words(part), "\(part)\n---\n\(shown)")
            let opened = part.contains("```swift\n") && !part.contains("{}\n```")
            if case .code(language: "swift", _, _)? = blocks.last {} else { precondition(!opened, part) }
            if case .text(let last)? = blocks.last { precondition(!last.contains { $0.text == "Intro bold text:" && $0.heading > 0 }) }
        }

        func expect(_ found: [String], _ parts: [String], line: UInt = #line) { precondition(found == parts, "\(found)", line: line) }
        func colored(_ language: String, _ code: String) -> [String] {
            var found: [String] = []
            _ = CodeSyntax.named(language)!.find(in: code, from: 0) { found.append("\($0) \((code as NSString).substring(with: $1))") }
            return found
        }
        expect(colored("ts", "const a = await b('c', 60_000); // d\nif (`e\n${f}`) g"), ["keyword const", "keyword await", "function b", "string 'c'", "number 60_000", "comment // d", "keyword if", "string `e\n${f}`"])
        expect(colored("swift", "let s = \"\"\"\n\"a\" 1\n\"\"\" /* x\ny */ + \"\\\"b\""), ["keyword let", "string \"\"\"\n\"a\" 1\n\"\"\"", "comment /* x\ny */", "string \"\\\"b\""])
        expect(colored("python", "def f(x): # n\n  return '''a\nb'''"), ["keyword def", "function f", "comment # n", "keyword return", "string '''a\nb'''"])
        expect(colored("bash", "if a#b; then echo \"$c\" # d"), ["keyword if", "keyword then", "string \"$c\"", "comment # d"])
        expect(colored("json", "{\"a\" : \"b\", \"c\": [1.5, true]}"), ["function \"a\"", "string \"b\"", "function \"c\"", "number 1.5", "keyword true"])

        precondition(Theme.Typeface.hasFonts, "Inter is not in the app")
        precondition(TableStyle.risk("high", under: "risk") != nil && TableStyle.risk("high", under: "covered") == nil && TableStyle.risk("low", under: "risk") == nil)
        precondition(TableStyle.widths([50, 30], room: 100, least: 40) == [70, 30])
        precondition(TableStyle.widths([500, 30, 300], room: 430, least: 40) == [200, 30, 200])
        precondition(TableStyle.widths([500, 30, 300], room: 100, least: 40) == [40, 30, 40])
    }

    /// In a window that is not on the screen.
    @MainActor
    static func checkMarkdownViews() {
        final class Shown: ObservableObject { @Published var text = ""; @Published var width: CGFloat = 640; @Published var hidden = false }
        struct Host: View {
            @ObservedObject var shown: Shown
            var body: some View { MarkdownText(text: shown.text).frame(width: shown.width).fixedSize(horizontal: false, vertical: true).disabled(shown.hidden) }
        }
        let shown = Shown(), host = NSHostingView(rootView: Host(shown: shown))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 800), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        func texts(_ view: NSView? = nil) -> [ReadingTextView] {
            let view = view ?? host
            return (view as? ReadingTextView).map { [$0] } ?? view.subviews.flatMap { texts($0) }
        }
        func show(_ text: String) {
            shown.text = text
            for _ in 0..<3 {
                RunLoop.main.run(until: .now.addingTimeInterval(0.005))
                host.layoutSubtreeIfNeeded()
            }
        }
        func colors(_ view: ReadingTextView) -> [String] {
            var found: [String] = []
            view.textStorage!.enumerateAttribute(.foregroundColor, in: NSRange(location: 0, length: view.textStorage!.length)) { value, range, _ in found.append("\(range) \(String(describing: value))") }
            return found
        }

        // Written piece by piece, it looks as when it arrives at once, and the views stay.
        let long = String(repeating: "let value = \"0123456789\" // note\n", count: 320)
        let answer = "## Plan\n\nOne\ntwo `c`\n\n- a\n- [x] b\n\n| A | B |\n|---|---|\n| 1 | 2 |\n\n```swift\n\(long)let s = \"\"\"\n1\n\"\"\"\n```\n\nEnd"
        var end = answer.startIndex
        while end < answer.endIndex {
            end = answer.index(end, offsetBy: end < answer.index(answer.startIndex, offsetBy: 90) ? 1 : 997, limitedBy: answer.endIndex) ?? answer.endIndex
            show(String(answer[..<end]))
        }
        show(answer)
        let grown = texts(), looks = grown.map(colors)
        precondition(grown.count == 4 && grown[2].string.hasPrefix(long), "\(grown.map(\.string))")
        show("")
        show(answer)
        precondition(texts().map(colors) == looks && texts().map(\.string) == grown.map(\.string))

        // Selected across paragraphs, and copied as plain text.
        let first = texts()[0], board = NSPasteboard(name: .init(UUID().uuidString))
        defer { board.releaseGlobally() }
        first.selectAll(nil)
        precondition(first.writablePasteboardTypes == [.string] && first.writeSelection(to: board, type: .string))
        precondition(board.string(forType: .string) == "Plan\n\nOne\ntwo c\n\n• a\n✓ b", board.string(forType: .string) ?? "")
        texts()[1].selectAll(nil)
        precondition(texts()[1].selectedText == "A\tB\n1\t2")

        // Back at an earlier width, all of the text fits again.
        show(String(repeating: "Some words to wrap. ", count: 60) + "\n\n- " + String(repeating: "And more of them. ", count: 40))
        // A zoomed chat is rarely a whole number of points wide: also where the
        // last part of a point decides whether a word fits.
        let probe = texts()[0], edges = 2 * ReadingTextView.chipPadding
        let close = (500...760).map { CGFloat($0) }.filter { probe.size(width: $0 - 0.4).height > probe.size(width: $0).height }.map { $0 - 0.4 - edges }
        precondition(!close.isEmpty)
        for width in close.prefix(3) + [500, 640, 500, 640, 760, 500, 640] {
            shown.width = width
            show(shown.text)
            let view = texts()[0], used = view.layoutManager!.usedRect(for: view.textContainer!)
            let height = view.frame.height - 2 * view.textContainerInset.height
            precondition(view.textContainer!.size.width == view.frame.width && used.maxY <= height + 1 && height < used.maxY + 2,
                         "\(width): \(view.frame) \(used)")
        }

        // Tab stays in the message box, and a hidden chat takes no clicks.
        precondition(!texts()[0].canBecomeKeyView && texts()[0].isSelectable)
        shown.hidden = true
        show(shown.text)
        precondition(!texts()[0].isSelectable)
        shown.hidden = false

        // Wide content scrolls by itself, and code lines do not wrap.
        show("```\n\(String(repeating: "x", count: 300))\n```\n\n|\(String(repeating: " column |", count: 12))\n|\(String(repeating: "---|", count: 12))\n")
        for view in texts() {
            let scroll = view.enclosingScrollView!
            precondition(scroll.frame.width <= 640 && view.frame.width > scroll.contentSize.width && view.frame.height < 80, "\(view.frame) \(scroll.frame)")
        }
    }
}
