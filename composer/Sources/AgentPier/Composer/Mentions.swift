import AppKit

/// `$skill` and `/command` in a message, drawn with an icon in place of the
/// sign. The characters stay as typed, so drafts, copy and send do not change.
@MainActor
enum Mentions {
    private static let word = try! NSRegularExpression(pattern: #"(?<![^\s(\[{])[$/][^\s$]+?(?=[.,;:!?)\]}]*(?:\s|$))"#)

    /// Only names that an account or folder listed, so `$PATH` stays plain.
    static func ranges(in text: String) -> [NSRange] {
        let known = SuggestionUpdates.shared.words
        guard !known.isEmpty else { return [] }
        return word.matches(in: text, range: NSRange(location: 0, length: text.utf16.count)).map(\.range)
            .filter { known.contains((text as NSString).substring(with: $0)) }
    }

    /// Styles the mentions of `text` again, and clears those that are none now.
    static func apply(to text: NSMutableAttributedString) {
        text.enumerateAttribute(.mention, in: NSRange(location: 0, length: text.length)) { old, range, _ in
            guard old != nil else { return }
            text.removeAttribute(.mention, range: range)
            text.removeAttribute(.kern, range: range)
            text.addAttribute(.foregroundColor, value: NSColor(Theme.Palette.textPrimary), range: range)
        }
        for range in ranges(in: text.string) {
            text.addAttributes([.mention: true, .foregroundColor: NSColor(Theme.Palette.codeKeyword)], range: range)
            // The sign is not drawn, and makes room for the icon.
            text.addAttributes([.foregroundColor: NSColor.clear, .kern: 9.zoomed], range: NSRange(location: range.location, length: 1))
        }
    }
}

extension NSAttributedString.Key {
    static let mention = NSAttributedString.Key("AgentPierMention")
}
