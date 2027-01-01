import AppKit

/// The `[words](address)` web links of the user's messages. A draft and a sent
/// message hold this Markdown; a message box and a bubble show the words.
enum MessageLinks {
    struct Link: Equatable {
        /// In the shown text, in UTF-16.
        var range: NSRange
        var address: String
        var identifier: UUID? = nil
    }

    /// The clipboard's text as the address of a link, or nil where it is not
    /// one web address. Characters that would end the link are encoded, which
    /// leads to the same page.
    static func address(_ clipboard: String) -> String? {
        var address = clipboard.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !address.contains(where: \.isWhitespace), Markdown.web(URL(string: address)) != nil else { return nil }
        for (sign, code) in [("\\", "%5C"), ("<", "%3C"), (">", "%3E")] { address = address.replacingOccurrences(of: sign, with: code) }
        var depth = 0
        let balanced = address.allSatisfy { character in
            depth += character == "(" ? 1 : character == ")" ? -1 : 0
            return depth >= 0
        } && depth == 0
        if !balanced { address = address.replacingOccurrences(of: "(", with: "%28").replacingOccurrences(of: ")", with: "%29") }
        return address
    }

    /// The Markdown of a shown text. The links are in order and do not overlap.
    static func write(_ text: String, _ links: [Link]) -> String {
        let text = text as NSString
        var result = "", end = 0
        for link in links {
            // A link is on one line: each line of a longer one is its own.
            var start = link.range.location
            for line in text.substring(with: link.range).split(separator: "\n", omittingEmptySubsequences: false) {
                let range = NSRange(location: start, length: line.utf16.count)
                start = range.upperBound + 1
                guard !line.allSatisfy(\.isWhitespace) else { continue }
                result += text.substring(with: NSRange(location: end, length: range.location - end))
                // "!" before a link would make it an image.
                if result.hasSuffix("!") { result.insert("\\", at: result.index(before: result.endIndex)) }
                result += "[\(escaped(String(line)))](\(link.address))"
                end = range.upperBound
            }
        }
        return result + text.substring(from: end)
    }

    /// The shown text and its links. Code and images stay as typed.
    static func read(_ markdown: String) -> (text: String, links: [Link]) {
        guard markdown.contains("](") else { return (markdown, []) }
        var text = "", links: [Link] = []
        var prose = ""
        var fence: Substring?, indented = false, blank = true, inList = false

        func endProse() {
            let source = Array(prose)
            var index = 0
            while index < source.count {
                let character = source[index]
                if character == "\\", index + 1 < source.count {
                    if source[index + 1] == "!", link(in: source, at: index + 2) != nil {
                        text += "!"
                    } else {
                        text += String(source[index...index + 1])
                    }
                    index += 2
                } else if character == "`" {
                    let end = codeEnd(in: source, at: index)
                    text += String(source[index..<end])
                    index = end
                } else if character == "!", let image = link(in: source, at: index + 1) {
                    text += String(source[index..<image.end])
                    index = image.end
                } else if character == "[", let found = link(in: source, at: index) {
                    links.append(Link(range: NSRange(location: text.utf16.count, length: found.words.utf16.count), address: found.address))
                    text += found.words
                    index = found.end
                } else {
                    text.append(character)
                    index += 1
                }
            }
            prose = ""
        }

        let lines = markdown.split(separator: "\n", omittingEmptySubsequences: false)
        for (number, line) in lines.enumerated() {
            let whole = number == lines.count - 1 ? String(line) : line + "\n"
            let content = line.drop { $0 == " " || $0 == "\t" }
            let run = content.prefix { $0 == content.first }
            let fences = (content.first == "`" || content.first == "~") && run.count >= 3
                && !(content.first == "`" && content.dropFirst(run.count).contains("`"))
            if let open = fence {
                text += whole
                if fences, run.first == open.first, run.count >= open.count,
                   content.dropFirst(run.count).allSatisfy(\.isWhitespace) { fence = nil }
            } else if fences {
                endProse()
                fence = run
                text += whole
            } else if content.allSatisfy(\.isWhitespace) {
                // Inline code ends with its paragraph.
                endProse()
                text += whole
                blank = true
                continue
            } else if !inList, blank || indented, line.hasPrefix("    ") || line.hasPrefix("\t") {
                endProse()
                text += whole
                indented = true
                blank = false
                continue
            } else {
                if content.wholeMatch(of: #/(?:[-*+]|[0-9]{1,9}[.)])[ \t].*/#) != nil {
                    inList = true
                } else if blank, content.startIndex == line.startIndex {
                    inList = false
                }
                prose += whole
            }
            (indented, blank) = (false, false)
        }
        endProse()
        return (text, links)
    }

    /// After the code that begins with the backticks at `start`, or after the
    /// backticks alone where nothing closes them.
    private static func codeEnd(in source: [Character], at start: Int) -> Int {
        var open = start
        while open < source.count, source[open] == "`" { open += 1 }
        var index = open
        while index < source.count {
            guard source[index] == "`" else { index += 1; continue }
            var end = index
            while end < source.count, source[end] == "`" { end += 1 }
            if end - index == open - start { return end }
            index = end
        }
        return open
    }

    /// The link that begins at `start`.
    private static func link(in source: [Character], at start: Int) -> (words: String, address: String, end: Int)? {
        guard start < source.count, source[start] == "[" else { return nil }
        var index = start + 1, depth = 1, words = ""
        while index < source.count {
            let character = source[index]
            if character == "\\", index + 1 < source.count, "\\[]`".contains(source[index + 1]) {
                words.append(source[index + 1])
                index += 2
                continue
            }
            if character == "`" {
                let end = codeEnd(in: source, at: index)
                words += String(source[index..<end])
                index = end
                continue
            }
            if character.isNewline { return nil }
            if character == "[" { depth += 1 }
            if character == "]" { depth -= 1 }
            if depth == 0 { break }
            words.append(character)
            index += 1
        }
        // A link inside the words would count, and not this one.
        guard depth == 0, !words.isEmpty, index + 1 < source.count, source[index + 1] == "(",
              read(String(source[start + 1..<index])).links.isEmpty else { return nil }
        index += 2
        var address = ""
        while index < source.count, !source[index].isWhitespace {
            if source[index] == "(" { depth += 1 }
            if source[index] == ")" {
                if depth == 0 { break }
                depth -= 1
            }
            address.append(source[index])
            index += 1
        }
        guard index < source.count, source[index] == ")", Markdown.web(URL(string: address)) != nil else { return nil }
        return (words, address, index + 1)
    }

    /// Brackets, backslashes and a lone backtick would break the link. Code keeps them.
    private static func escaped(_ words: String) -> String {
        let source = Array(words)
        var result = "", index = 0
        while index < source.count {
            if source[index] == "`" {
                let end = codeEnd(in: source, at: index)
                let code = String(source[index..<end])
                result += code.allSatisfy({ $0 == "`" }) ? String(repeating: "\\`", count: code.count) : code
                index = end
            } else {
                if "\\[]".contains(source[index]) { result += "\\" }
                result.append(source[index])
                index += 1
            }
        }
        return result
    }
}

// MARK: In a message box

/// One link of a message box. Each is its own object, so that two links next to
/// each other stay two, also with one address.
final class BoxLink: NSObject {
    let address: String
    let identifier: UUID
    init(_ address: String, identifier: UUID = UUID()) {
        self.address = address
        self.identifier = identifier
    }
}

extension NSAttributedString.Key {
    static let boxLink = NSAttributedString.Key("AgentPierBoxLink")
}

extension MessageLinks {
    /// Shows Markdown links without changing the surrounding text attributes.
    @MainActor
    static func attributedString(
        _ markdown: String,
        attributes: [NSAttributedString.Key: Any],
        identifiers: [UUID] = []
    ) -> NSAttributedString {
        var plain = attributes
        for key in [.boxLink, .underlineStyle, .toolTip] as [NSAttributedString.Key] { plain[key] = nil }
        plain[.foregroundColor] = NSColor(Theme.Palette.textPrimary)
        let shown = read(markdown)
        let string = NSMutableAttributedString(string: shown.text, attributes: plain)
        for (index, link) in shown.links.enumerated() {
            let identifier = identifiers.count == shown.links.count ? identifiers[index] : nil
            string.addAttributes(style(BoxLink(link.address, identifier: identifier ?? UUID())), range: link.range)
        }
        return string
    }

    /// What a link adds to the text of a box.
    @MainActor
    static func style(_ link: BoxLink) -> [NSAttributedString.Key: Any] {
        [.boxLink: link, .underlineStyle: NSUnderlineStyle.single.rawValue,
         .foregroundColor: NSColor(Theme.Palette.focus), .toolTip: link.address]
    }

    /// The links of a box's text within `range`, counted from its start.
    static func links(of text: NSAttributedString, in range: NSRange) -> [Link] {
        var links: [Link] = []
        text.enumerateAttribute(.boxLink, in: range) { value, part, _ in
            guard let link = value as? BoxLink else { return }
            let part = NSRange(location: part.location - range.location, length: part.length)
            if let last = links.last, last.identifier == link.identifier,
               last.address == link.address, last.range.upperBound == part.location {
                links[links.count - 1].range.length += part.length
            } else {
                links.append(Link(range: part, address: link.address, identifier: link.identifier))
            }
        }
        return links
    }

    static func markdown(of text: NSAttributedString, in range: NSRange) -> String {
        write((text.string as NSString).substring(with: range), links(of: text, in: range))
    }
}
