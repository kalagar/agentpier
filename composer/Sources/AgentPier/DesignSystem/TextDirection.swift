import AppKit
import SwiftUI

/// Which way a paragraph reads. The system goes by its first letter, which is
/// wrong for Persian that begins with an English name.
enum TextDirection {
    /// A third of the words in Persian is enough, as English names are common in it.
    /// Code and paths do not count.
    static func of(_ paragraph: some StringProtocol) -> NSWritingDirection {
        var rtl = 0, ltr = 0
        let prose = String(paragraph).replacingOccurrences(of: "`[^`]*`", with: " ", options: .regularExpression)
        for word in prose.split(whereSeparator: \.isWhitespace) where !word.contains("/") {
            guard let letter = word.unicodeScalars.first(where: \.properties.isAlphabetic) else { continue }
            switch letter.value {
            case 0x0590...0x08FF, 0xFB1D...0xFDFF, 0xFE70...0xFEFF: rtl += 1
            default: ltr += 1
            }
        }
        return rtl == 0 && ltr == 0 ? .natural : 2 * rtl >= ltr ? .rightToLeft : .leftToRight
    }

    /// Persian letters, and the spaces and punctuation between them. As one run,
    /// so the font can see the words beside each other.
    private static let persianRuns: NSRegularExpression = {
        let letter = "[\\x{0600}-\\x{06FF}\\x{0750}-\\x{077F}\\x{08A0}-\\x{08FF}\\x{FB50}-\\x{FDFF}\\x{FE70}-\\x{FEFF}]"
        return try! NSRegularExpression(pattern: "\(letter)(?:[\\x{200C}\\x{200D} \\t.,:;!?()«»\"'\\-]*\(letter))*")
    }()

    /// Gives Persian text the chosen Persian font. Code keeps its own.
    static func applyFont(to text: NSMutableAttributedString) {
        let all = NSRange(location: 0, length: text.length)
        // Back to the first font: the choice, or what was typed here, may have changed.
        text.enumerateAttribute(.englishFont, in: all) { font, range, _ in
            guard let font else { return }
            text.addAttribute(.font, value: font, range: range)
            text.removeAttribute(.englishFont, range: range)
        }
        for match in persianRuns.matches(in: text.string, range: all) {
            text.enumerateAttributes(in: match.range) { attributes, range, _ in
                guard attributes[.chip] == nil, let font = attributes[.font] as? NSFont,
                      let persian = Theme.Typeface.persian(matching: font) else { return }
                text.addAttributes([.font: persian, .englishFont: font], range: range)
            }
        }
    }

    /// Gives each paragraph its own direction. The characters stay as they are.
    static func apply(to text: NSMutableAttributedString) {
        applyFont(to: text)
        let string = text.string as NSString
        var location = 0
        while location < string.length {
            let range = string.paragraphRange(for: NSRange(location: location, length: 0))
            location = range.upperBound
            var prose = ""
            text.enumerateAttribute(.chip, in: range) { chip, part, _ in prose += chip == nil ? string.substring(with: part) : " " }
            let direction = of(prose)
            let old = text.attribute(.paragraphStyle, at: range.location, effectiveRange: nil) as? NSParagraphStyle
            guard old?.baseWritingDirection ?? .natural != direction else { continue }
            let style = (old ?? .default).mutableCopy() as! NSMutableParagraphStyle
            style.baseWritingDirection = direction
            // A table column that is set to the left follows its Persian text.
            if !style.textBlocks.isEmpty, direction == .rightToLeft, style.alignment == .left { style.alignment = .natural }
            text.addAttribute(.paragraphStyle, value: style, range: range)
        }
    }
}

extension NSAttributedString.Key {
    /// The font that a Persian run had before.
    static let englishFont = NSAttributedString.Key("AgentPierEnglishFont")
}

extension String {
    /// For a one-line label: a mark that sets its direction. Only for display,
    /// never for text that can be copied or sent.
    var directed: String {
        switch TextDirection.of(self) {
        case .rightToLeft: "\u{200F}" + self
        case .leftToRight: "\u{200E}" + self
        default: self
        }
    }
}

extension String {
    var hasRightToLeft: Bool {
        unicodeScalars.contains { (0x0590...0x08FF).contains($0.value) || (0xFB1D...0xFDFF).contains($0.value) || (0xFE70...0xFEFF).contains($0.value) }
    }
    /// Where a one-line label sits in its row.
    var directedAlignment: Alignment { TextDirection.of(self) == .rightToLeft ? .trailing : .leading }
}

/// SwiftUI's `Text`, or, where there is Persian, a text view that gives each
/// paragraph its direction. Selecting and copying gives the original characters.
struct DirectedText: View {
    let text: String
    var shown: Text?
    var font: NSFont = Theme.Typeface.message
    var color = Theme.Palette.textPrimary
    /// Code stays left to right.
    var code = false
    /// Takes only the width that it needs, as in a message bubble.
    var hugs = false
    /// Shows the links of a message of the user as clickable words.
    var links = false

    var body: some View {
        let read = links ? MessageLinks.read(text) : (text: text, links: [])
        if !read.links.isEmpty || text.hasRightToLeft || links && !Mentions.ranges(in: read.text).isEmpty {
            DirectedTextView(text: read.text, links: read.links, font: font, color: NSColor(color), code: code, hugs: hugs, mentions: links)
                .alignmentGuide(.firstTextBaseline) { _ in font.ascender }
        } else {
            shown ?? Text(verbatim: text)
        }
    }
}

private struct DirectedTextView: NSViewRepresentable {
    let text: String
    let links: [MessageLinks.Link]
    let font: NSFont
    let color: NSColor
    let code, hugs, mentions: Bool

    final class Coordinator {
        /// Not the text view's copy, where the system puts other fonts for Persian.
        var shown: NSAttributedString?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> ReadingTextView {
        let view = ReadingTextView.make()
        view.wraps = true
        return view
    }

    func updateNSView(_ view: ReadingTextView, context: Context) {
        view.isSelectable = context.environment.isEnabled
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 3.zoomed
        if code { style.baseWritingDirection = .leftToRight }
        let string = NSMutableAttributedString(string: text, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
        for link in links {
            guard let url = URL(string: link.address) else { continue }
            string.addAttributes([.link: url, .toolTip: link.address], range: link.range)
        }
        if !code { TextDirection.apply(to: string) }
        if mentions { Mentions.apply(to: string) }
        guard context.coordinator.shown != string else { return }
        context.coordinator.shown = string
        view.textStorage?.setAttributedString(string)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: ReadingTextView, context: Context) -> CGSize? {
        if proposal.width == 0 { return .zero }
        let natural = ceil(nsView.textStorage?.size().width ?? 0) + 1
        let offered = proposal.width.flatMap { $0.isFinite && $0 > 0 ? $0.rounded(.down) : nil }
        let width = offered.map { hugs ? min($0, natural) : $0 } ?? natural
        return CGSize(width: width, height: nsView.size(width: width).height)
    }
}

/// Single-line and SwiftUI fields all type into the window's field editor.
@MainActor
func followTextDirectionInFields() {
    // The selection also changes when a field with text in it gets the cursor.
    for name in [NSText.didChangeNotification, NSTextView.didChangeSelectionNotification] {
        NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { note in
            MainActor.assumeIsolated {
                guard let editor = note.object as? NSTextView, editor.isFieldEditor, !editor.hasMarkedText(),
                      let storage = editor.textStorage else { return }
                TextDirection.apply(to: storage)
            }
        }
    }
}
