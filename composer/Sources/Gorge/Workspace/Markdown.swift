import Foundation

/// The parts of an answer, read with the system's Markdown parser.
enum Markdown {
    enum Block: Equatable {
        /// Neighbouring paragraphs, so that text can be selected across them.
        case text([Paragraph])
        case code(language: String, text: String, indent: CGFloat)
        case table(Table, indent: CGFloat)
        case divider
    }

    /// Text in one style.
    struct Span: Equatable {
        var text: String
        var bold = false, italic = false, struck = false, code = false
        /// Web addresses only: an answer may contain text from outside sources.
        var link: URL?
    }

    enum Marker: Equatable { case bullet, number(Int) }

    struct Paragraph: Equatable {
        var spans: [Span]
        /// 0 for normal text.
        var heading = 0
        /// In points at 100%: where the marker is, or else the text.
        var indent: CGFloat = 0
        /// On the first paragraph of a list item.
        var marker: Marker?
        /// For a step: whether it is done.
        var done: Bool?
        var quoted = false
        var isItem: Bool { marker != nil }
        var text: String { spans.map(\.text).joined() }

        /// The room for the marker.
        var gutter: CGFloat {
            if done != nil { return 30 }
            if case .number(let number) = marker { return number > 99 ? 34 : 26 }
            return marker == nil ? 0 : 20
        }
    }

    struct Table: Equatable {
        enum Alignment { case left, center, right }
        var columns: [Alignment]
        /// The first is the header. Each has as many cells as there are columns.
        var rows: [[[Span]]]
    }

    /// Reads a growing answer again and again, but each finished part only once.
    final class Reader {
        private var known: [(source: String, blocks: [Block])] = []

        func blocks(_ text: String) -> [Block] {
            let (parts, definitions) = Markdown.split(text)
            var result: [Block] = [], read: [(source: String, blocks: [Block])] = []
            for (index, part) in parts.enumerated() {
                var blocks: [Block]
                switch part {
                case .code(let language, let code):
                    blocks = [.code(language: language, text: code, indent: 0)]
                case .prose(var source):
                    // A link may be defined anywhere in the answer.
                    let used = definitions.filter { source.range(of: $0.label, options: .caseInsensitive) != nil }
                    if !used.isEmpty { source += "\n\n" + used.map(\.line).joined(separator: "\n") }
                    blocks = index < known.count && known[index].source == source ? known[index].blocks : Markdown.parse(source)
                    read.append((source, blocks))
                }
                if case .code = part { read.append(("", [])) }
                if case .text(let new)? = blocks.first, case .text(let old)? = result.last {
                    result[result.count - 1] = .text(old + new)
                    blocks.removeFirst()
                }
                result += blocks
            }
            known = read
            return result
        }
    }

    // MARK: Parts that can be read by themselves

    enum Part: Equatable {
        case prose(String)
        case code(language: String, text: String)
    }

    private struct Fence {
        let character: Character, count: Int, info: Substring

        /// Only for a line without its indent.
        init?(_ line: Substring) {
            guard let first = line.first, first == "`" || first == "~" else { return nil }
            let run = line.prefix { $0 == first }
            guard run.count >= 3 else { return nil }
            (character, count, info) = (first, run.count, line.dropFirst(run.count))
            if first == "`", info.contains("`") { return nil } // Inline code.
        }

        func isClosed(by line: Substring) -> Bool {
            guard let other = Fence(line) else { return false }
            return other.character == character && other.count >= count && other.info.allSatisfy(\.isWhitespace)
        }
    }

    private static let listItem = #/(?:[-*+]|[0-9]{1,9}[.)])(?:[ \t].*)?/#
/// Also after the signs of lists and quotes: the parser takes it away there too.
    private static let definition = #/((?:(?:[-*+]|[0-9]{1,9}[.)])[ \t]+|>[ \t]*)*)(\[[^\]]+\]):(.*)/#
    private static let address = #/[ \t]*(?:<https?://[^>\s]+>|https?://\S+)(?:[ \t]+(?:"[^"]*"|'[^']*'|\([^)]*\)))?[ \t]*/#.ignoresCase()

    /// Code blocks, and the text between them in pieces that end at empty lines.
    /// Also the lines that define links, such as `[1]: https://…`.
    static func split(_ text: String) -> (parts: [Part], definitions: [(label: String, line: String)]) {
        var parts: [Part] = [], definitions: [(label: String, line: String)] = []
        var lines: [Substring] = []
        /// Of a code block inside `lines`, and of one that is a part of its own.
        var inner: Fence?, outer: Fence?
        var inList = false, afterEmpty = false
        /// Of `lines`, in bytes.
        var size = 0

        func endProse() {
            if lines.contains(where: { !$0.allSatisfy(\.isWhitespace) }) { parts.append(.prose(lines.joined(separator: "\n"))) }
            (lines, inner, inList, afterEmpty, size) = ([], nil, false, false, 0)
        }
        func endCode(_ fence: Fence) {
            let language = fence.info.split(whereSeparator: \.isWhitespace).first ?? ""
            parts.append(.code(language: String(language), text: lines.joined(separator: "\n")))
            (lines, outer) = ([], nil)
        }

        // A line can end with "\r\n", which is one character.
        let all = text.split(omittingEmptySubsequences: false) { $0 == "\n" || $0 == "\r\n" }
        for (index, line) in all.enumerated() {
            if let fence = outer {
                if line.prefix(while: { $0 == " " }).count < 4, fence.isClosed(by: line.drop { $0 == " " }) {
                    endCode(fence)
                } else if index < all.count - 1 || !line.isEmpty {
                    lines.append(line)
                }
                continue
            }
            size += line.utf8.count
            let content = line.drop { $0 == " " || $0 == "\t" }, indented = content.startIndex > line.startIndex
            if content.isEmpty {
                lines.append(line)
                afterEmpty = true
                continue
            }
            if let fence = inner {
                if fence.isClosed(by: content) { inner = nil }
                if indented || !inList {
                    lines.append(line)
                    continue
                }
                inner = nil // The list ended, and its code with it.
            }
            if !indented {
                if let fence = Fence(line) {
                    endProse()
                    outer = fence
                    continue
                }
                let item = line.wholeMatch(of: listItem) != nil
                if afterEmpty, !(inList && item) { endProse() }
                // A long list in pieces. Not a numbered one: "1." can stand before every item.
                if inList, item, size > 2000, line.first?.isNumber == false { endProse() }
                if item { inList = true }
            } else if let fence = Fence(content) {
                inner = fence
            }
            afterEmpty = false

            // "Text" and "-" would be a heading until the rest of a list item arrives.
            if index == all.count - 1, !lines.isEmpty, ["-", "--", "=", "=="].contains(content.prefix { $0 != " " }), content.allSatisfy({ "-= ".contains($0) }) { continue }
            if content.contains("]:"), let match = content.wholeMatch(of: definition) {
                let label = String(match.2)
                if match.1.isEmpty, match.3.wholeMatch(of: address) != nil, isUsed(label, in: text) {
                    definitions.append((label, String(content)))
                } else {
                    // A footnote, a source or just text. The parser would take it away.
                    lines.append(line[..<match.2.startIndex] + "\\" + line[match.2.startIndex...])
                    continue
                }
            }
            lines.append(line)
        }
        if let outer { endCode(outer) } else { endProse() }
        return (parts, definitions)
    }

    /// Whether the label is there more than once.
    private static func isUsed(_ label: String, in text: String) -> Bool {
        guard let first = text.range(of: label, options: .caseInsensitive) else { return false }
        return text.range(of: label, options: .caseInsensitive, range: first.upperBound..<text.endIndex) != nil
    }

    // MARK: One part

    static func parse(_ source: String) -> [Block] {
        let options = AttributedString.MarkdownParsingOptions(allowsExtendedAttributes: false, interpretedSyntax: .full,
                                                              failurePolicy: .returnPartiallyParsedIfPossible)
        guard let parsed = try? AttributedString(markdown: source, options: options) else {
            return [.text([Paragraph(spans: [Span(text: source)])])]
        }
        var blocks: [Block] = []
        /// The markers of list items whose first paragraph was read, by the parser's number.
        var items: [Int: Paragraph] = [:]
        var table: (id: Int, columns: Int, row: Int)?

        var paragraphs: [Paragraph] = []
        func add(_ paragraph: Paragraph) { paragraphs.append(paragraph) }
        func endText() {
            if !paragraphs.isEmpty { blocks.append(.text(paragraphs)) }
            paragraphs = []
        }

        for (intent, range) in parsed.runs[\.presentationIntent] {
            let content = parsed[range]
            var paragraph = Paragraph(spans: spans(content))
            var code: String?, cell: (row: Int, column: Int) = (0, 0), columns: [PresentationIntent.TableColumn] = [], tableID = 0
            var divider = false
            // From the outside to the inside.
            let components = (intent?.components ?? []).reversed() as [PresentationIntent.IntentType]
            for (index, component) in components.enumerated() {
                switch component.kind {
                case .blockQuote:
                    paragraph.indent += 20
                    paragraph.quoted = true
                case .listItem(let ordinal):
                    if let item = items[component.identity] {
                        paragraph.indent += item.gutter
                        continue
                    }
                    var marked = Paragraph(spans: [], indent: paragraph.indent, quoted: paragraph.quoted)
                    if index > 0, case .orderedList = components[index - 1].kind { marked.marker = .number(ordinal) } else { marked.marker = .bullet }
                    // "- - a", or an item that begins with code: its marker has a line of its own.
                    if case .paragraph? = components.dropFirst(index + 1).first?.kind {
                        marked.spans = paragraph.spans
                        marked.done = takeCheck(&marked.spans)
                        paragraph = marked
                    } else if case .header(let level)? = components.dropFirst(index + 1).first?.kind {
                        marked.spans = paragraph.spans
                        marked.heading = level
                        paragraph = marked
                    } else {
                        add(marked)
                        paragraph.indent += marked.gutter
                    }
                    items[component.identity] = marked
                case .header(let level): paragraph.heading = level
                case .codeBlock(let language): code = language ?? ""
                case .thematicBreak: divider = true
                case .table(let value): (columns, tableID) = (value, component.identity)
                case .tableRow(let row): cell.row = row
                case .tableCell(let column): cell.column = column
                default: break
                }
            }

            if code != nil || divider || !columns.isEmpty { endText() }
            if let code {
                var text = String(content.characters)
                if text.hasSuffix("\n") { text.removeLast() }
                let language = code.split(whereSeparator: \.isWhitespace).first ?? ""
                // The parser's word for a block without a language.
                blocks.append(.code(language: language == "<none>" ? "" : String(language), text: text, indent: paragraph.indent))
            } else if divider {
                blocks.append(.divider)
            } else if !columns.isEmpty {
                if table?.id != tableID {
                    table = (tableID, columns.count, 0)
                    blocks.append(.table(Table(columns: columns.map {
                        switch $0.alignment { case .center: .center; case .right: .right; default: .left }
                    }, rows: []), indent: paragraph.indent))
                }
                // The parser leaves out empty cells.
                guard case .table(var value, let indent)? = blocks.last, cell.column < value.columns.count else { continue }
                while value.rows.count <= cell.row { value.rows.append(Array(repeating: [], count: value.columns.count)) }
                value.rows[cell.row][cell.column] = paragraph.spans
                blocks[blocks.count - 1] = .table(value, indent: indent)
            } else {
                add(paragraph)
            }
        }
        endText()
        return blocks
    }

    /// Removes "[x] " or "[ ] " from the beginning of a list item.
    private static func takeCheck(_ spans: inout [Span]) -> Bool? {
        guard let first = spans.first, !first.code, first.link == nil else { return nil }
        for (sign, done) in [("[x]", true), ("[X]", true), ("[ ]", false)] {
            guard first.text.hasPrefix(sign) else { continue }
            let rest = first.text.dropFirst(3)
            guard rest.isEmpty ? spans.count == 1 : rest.first == " " else { return nil }
            spans[0].text = String(rest.dropFirst())
            return done
        }
        return nil
    }

    private static func spans(_ text: AttributedSubstring) -> [Span] {
        var spans: [Span] = []
        for run in text.runs {
            var span = Span(text: String(text[run.range].characters))
            let intent = run.inlinePresentationIntent ?? []
            // The line breaks of the agent count, as in its own terminal.
            if intent.contains(.softBreak) || intent.contains(.lineBreak) { span.text = "\n" }
            // Raw HTML ends with the line break after it.
            if intent.contains(.blockHTML), span.text.hasSuffix("\n") { span.text.removeLast() }
            span.bold = intent.contains(.stronglyEmphasized)
            span.italic = intent.contains(.emphasized)
            span.struck = intent.contains(.strikethrough)
            span.code = intent.contains(.code)
            if let url = run.imageURL {
                // Never loaded. Without a description the parser gives a placeholder.
                if span.text == "\u{FFFC}" { span.text = url.absoluteString }
                span.link = web(run.link ?? url)
            } else {
                span.link = web(run.link)
            }
            if var last = spans.last, last.text != "", { last.text = span.text; return last == span }() {
                spans[spans.count - 1].text += span.text
            } else {
                spans.append(span)
            }
        }
        return spans
    }

    static func web(_ url: URL?) -> URL? {
        guard let url, ["http", "https"].contains(url.scheme?.lowercased()), url.host()?.isEmpty == false else { return nil }
        return url
    }
}

// MARK: Colours of code

/// Finds the parts of code that have a colour. Not a parser: good enough to read.
struct CodeSyntax {
    enum Kind { case comment, string, number, keyword, function }

    let name: String
    private let pattern: NSRegularExpression
    private let keywords: Set<Substring>

    private init(_ name: String, comment: String, string: String, keywords: String) {
        self.name = name
        // An unfinished comment or string goes on to the end, as it does while it is written.
        pattern = try! NSRegularExpression(pattern: "(\(comment))|(\(string))|(\\b\\d\\w*+(?:\\.\\d\\w*+)?+)|([\\p{L}_$][\\w$]*+)(\\()?+")
        self.keywords = Set(keywords.split(separator: " "))
    }

    private static let slashes = #"//[^\n]*+|/\*(?:[^*]|\*(?!/))*+(?:\*/)?+"#
    private static let double = #""(?:\\.|[^"\\\n])*+"?+"#
    private static let single = #"'(?:\\.|[^'\\\n])*+'?+"#
    private static let script = "abstract as async await break case catch class const continue debugger default delete do else enum export extends false finally for from function get if implements import in instanceof interface let new null of private protected public readonly return satisfies set static super switch this throw true try type typeof undefined var void while yield"

    private static let swift = CodeSyntax("Swift", comment: slashes, string: #""""(?:\\.|[^"\\]|"(?!""))*+(?:""")?+|"# + double,
        keywords: "actor any as associatedtype async await break case catch class continue default defer deinit do else enum extension fallthrough false fileprivate final for func guard if import in indirect init inout internal is isolated lazy let mutating nil nonisolated open operator override private protocol public repeat rethrows return self Self some static struct subscript super switch throw throws true try typealias unowned var weak where while")
    private static let typeScript = CodeSyntax("TypeScript", comment: slashes, string: double + "|" + single + #"|`(?:\\[\s\S]|[^`\\])*+`?+"#, keywords: script)
    private static let javaScript = CodeSyntax("JavaScript", comment: slashes, string: double + "|" + single + #"|`(?:\\[\s\S]|[^`\\])*+`?+"#, keywords: script)
    private static let python = CodeSyntax("Python", comment: #"#[^\n]*+"#,
        string: #""""(?:\\[\s\S]|[^"\\]|"(?!""))*+(?:""")?+|'''(?:\\[\s\S]|[^'\\]|'(?!''))*+(?:''')?+|"# + double + "|" + single,
        keywords: "False None True and as assert async await break case class continue def del elif else except finally for from global if import in is lambda match nonlocal not or pass raise return self try while with yield")
    private static let shell = CodeSyntax("Shell", comment: #"(?<!\S)#[^\n]*+"#, string: #""(?:\\[\s\S]|[^"\\])*+"?+|'[^']*+'?+"#,
        keywords: "case do done elif else esac export fi for function if in local readonly return select set shift source then trap unset until while")
    /// Names look like functions, so they differ from values.
    private static let json = CodeSyntax("JSON", comment: slashes, string: double, keywords: "true false null")

    static func named(_ language: String) -> CodeSyntax? {
        switch language.lowercased() {
        case "swift": swift
        case "typescript", "ts", "tsx", "mts", "cts": typeScript
        case "javascript", "js", "jsx", "mjs", "cjs": javaScript
        case "python", "py", "python3": python
        case "shell", "sh", "bash", "zsh": shell
        case "json", "jsonc", "json5": json
        default: nil
        }
    }

    /// From a position where an earlier search can be continued. Returns the
    /// next such position: the last two finds may change when text follows.
    func find(in text: String, from start: Int, _ found: (Kind, NSRange) -> Void) -> Int {
        let source = text as NSString
        var last = (start, start)
        pattern.enumerateMatches(in: text, options: .withTransparentBounds, range: NSRange(location: start, length: source.length - start)) { match, _, _ in
            guard let match else { return }
            last = (last.1, match.range.location)
            if match.range(at: 1).length > 0 {
                found(.comment, match.range)
            } else if match.range(at: 2).length > 0 {
                found(name == "JSON" && Self.isKey(source, after: match.range.upperBound) ? .function : .string, match.range)
            } else if match.range(at: 3).length > 0 {
                found(.number, match.range)
            } else {
                let word = match.range(at: 4)
                if keywords.contains(source.substring(with: word)[...]) {
                    found(.keyword, word)
                } else if match.range(at: 5).length > 0 {
                    found(.function, word)
                }
            }
        }
        return last.0
    }

    private static func isKey(_ text: NSString, after position: Int) -> Bool {
        var position = position
        while position < text.length, [9, 10, 13, 32].contains(text.character(at: position)) { position += 1 }
        return position < text.length && text.character(at: position) == 58 // ":"
    }
}
