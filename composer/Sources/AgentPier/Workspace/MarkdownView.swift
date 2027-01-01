import AppKit
import SwiftUI

private typealias Palette = Theme.Palette
private typealias Typeface = Theme.Typeface

/// An answer, or a plan to approve, as formatted text.
struct MarkdownText: View {
    let text: String
    @State private var reader = Markdown.Reader()

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            ForEach(Array(reader.blocks(text).enumerated()), id: \.offset) { _, block in
                switch block {
                case .text(let paragraphs):
                    ParagraphsView(paragraphs: paragraphs, scale: Zoom.shared.scale, style: Theme.Choice.shared.typeKey)
                        .padding(.horizontal, -ReadingTextView.chipPadding.zoomed)
                case .code(let language, let text, let indent):
                    CodeBlock(language: language, text: text).padding(.leading, indent.zoomed)
                case .table(let table, let indent):
                    TableView(table: table, scale: Zoom.shared.scale, style: Theme.Choice.shared.typeKey).framed().padding(.leading, indent.zoomed)
                case .divider:
                    Rectangle().fill(Palette.divider).frame(height: 1).accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private extension View {
    /// Figma's frame around a table and a code block.
    func framed() -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.send)
        return padding(1)
            .background(Palette.elevated)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Palette.border))
    }
}

private struct CodeBlock: View {
    let language: String
    let text: String

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(CodeSyntax.named(language)?.name ?? language)
                    .font(Typeface.secondary.weight(.medium))
                    .lineLimit(1)
                Spacer()
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                } label: {
                    HStack(spacing: 6.zoomed) {
                        Image(systemName: "doc.on.doc").font(Theme.font(11)).frame(width: 14.zoomed, height: 14.zoomed)
                        Text("Copy").font(Typeface.secondary)
                    }
                    .padding(.horizontal, Theme.Space.xs)
                    .padding(.vertical, Theme.Space.xxs)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Copy code")
            }
            .foregroundStyle(Palette.textSecondary)
            .padding(.horizontal, 14.zoomed)
            .frame(height: 42.zoomed)
            .background(Palette.popoverBackground)
            Rectangle().fill(Palette.border).frame(height: 1)
            CodeText(text: text, language: language, scale: Zoom.shared.scale)
        }
        .framed()
    }
}

// MARK: Text views

extension NSAttributedString.Key {
    /// On inline code: the colour of the chip behind it.
    static let chip = NSAttributedString.Key("AgentPierChip")
    /// On the sign of a step, whether it is done: an icon in its place.
    fileprivate static let step = NSAttributedString.Key("AgentPierStep")
    /// What this character is on the clipboard.
    fileprivate static let copied = NSAttributedString.Key("AgentPierCopied")
}

/// Text to read, select and copy. SwiftUI's `Text` has no hanging indents or
/// chips, and draws all of a long text again for each new word.
final class ReadingTextView: NSTextView, NSTextViewDelegate {
    static let chipPadding: CGFloat = 4

    static func make(padding: CGFloat = 0, inset: NSSize = .zero) -> ReadingTextView {
        let storage = NSTextStorage(), manager = ReadingLayoutManager(), container = NSTextContainer(size: NSSize(width: 100, height: CGFloat.greatestFiniteMagnitude))
        storage.addLayoutManager(manager)
        manager.addTextContainer(container)
        container.widthTracksTextView = false
        container.lineFragmentPadding = padding
        let view = ReadingTextView(frame: .zero, textContainer: container)
        view.textContainerInset = inset
        view.isEditable = false
        view.drawsBackground = false
        view.isVerticallyResizable = false
        view.isHorizontallyResizable = false
        view.linkTextAttributes = [.foregroundColor: NSColor(Palette.focus), .cursor: NSCursor.pointingHand]
        view.delegate = view
        return view
    }

    /// Whether the lines end at the edge of the view.
    var wraps = false

    /// A new width of the text makes the system set the frame again.
    private var measuring = false

    // SwiftUI does not ask for the size again at a width that it knows.
    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        wrapAtEdge()
    }

    // Also when another width was only asked for.
    override func viewWillDraw() {
        wrapAtEdge()
        super.viewWillDraw()
    }

    private func wrapAtEdge() {
        if wraps, !measuring, let textContainer, textContainer.size.width != frame.width { textContainer.size.width = frame.width }
    }

    /// Tab stays in the message box.
    override var canBecomeKeyView: Bool { false }

    /// The size of the text for a width, or its own size without one.
    func size(width: CGFloat?) -> NSSize {
        guard let layoutManager, let textContainer else { return .zero }
        measuring = true
        defer { measuring = false }
        let inset = textContainerInset, target = width.map { max($0 - 2 * inset.width, 1) } ?? 1_000_000
        if textContainer.size.width != target { textContainer.size = NSSize(width: target, height: .greatestFiniteMagnitude) }
        layoutManager.ensureLayout(for: textContainer)
        let used = layoutManager.usedRect(for: textContainer)
        return NSSize(width: ceil(used.maxX + 2 * inset.width), height: ceil(used.maxY + 2 * inset.height))
    }

    func textView(_ textView: NSTextView, clickedOnLink link: Any, at index: Int) -> Bool {
        if let url = Markdown.web(link as? URL) { NSWorkspace.shared.open(url) }
        return true
    }

    // Plain text only: the colours are for a dark window.
    override var writablePasteboardTypes: [NSPasteboard.PasteboardType] { [.string] }

    override func writeSelection(to pasteboard: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool {
        guard type == .string else { return false }
        return pasteboard.setString(selectedText, forType: .string)
    }

    var selectedText: String {
        guard let textStorage else { return "" }
        return selectedRanges.map(\.rangeValue).map { range in
            var text = ""
            textStorage.enumerateAttribute(.copied, in: range) { value, part, _ in
                text += value as? String ?? textStorage.mutableString.substring(with: part)
            }
            return text
        }.joined(separator: "\n")
    }
}

final class ReadingLayoutManager: NSLayoutManager {
    override func drawBackground(forGlyphRange glyphs: NSRange, at origin: NSPoint) {
        if let textStorage, let container = textContainers.first {
            let characters = characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
            textStorage.enumerateAttribute(.chip, in: characters) { value, range, _ in
                guard let color = value as? NSColor else { return }
                eachLine(of: glyphRange(forCharacterRange: range, actualCharacterRange: nil), in: container) { rect, baseline in
                    let padding = ReadingTextView.chipPadding.zoomed
                    let chip = NSRect(x: rect.minX - padding, y: baseline - 14.zoomed, width: rect.width + 2 * padding, height: 20.zoomed)
                    color.setFill()
                    NSBezierPath(roundedRect: chip.offsetBy(dx: origin.x, dy: origin.y), xRadius: Theme.Radius.key, yRadius: Theme.Radius.key).fill()
                }
            }
            textStorage.enumerateAttribute(.mention, in: characters) { value, range, _ in
                guard value != nil, let icon = Self.mentionIcon() else { return }
                // On the sign, which is not drawn.
                let sign = NSRange(location: range.location, length: 1)
                let kern = textStorage.attribute(.kern, at: sign.location, effectiveRange: nil) as? CGFloat ?? 0
                eachLine(of: glyphRange(forCharacterRange: sign, actualCharacterRange: nil), in: container) { rect, baseline in
                    let middle = NSPoint(x: rect.minX + (rect.width + kern) / 2 - 1 + origin.x, y: baseline - 5.zoomed + origin.y)
                    icon.draw(in: NSRect(x: middle.x - icon.size.width / 2, y: middle.y - icon.size.height / 2, width: icon.size.width, height: icon.size.height),
                              from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
                }
            }
            textStorage.enumerateAttribute(.step, in: characters) { value, range, _ in
                guard let done = value as? Bool, let icon = Self.icon(done) else { return }
                eachLine(of: glyphRange(forCharacterRange: range, actualCharacterRange: nil), in: container) { rect, baseline in
                    let middle = NSPoint(x: (self.isRightToLeft(range.location) ? rect.maxX - 8.zoomed : rect.minX + 8.zoomed) + origin.x, y: baseline - 5.zoomed + origin.y)
                    icon.draw(in: NSRect(x: middle.x - icon.size.width / 2, y: middle.y - icon.size.height / 2, width: icon.size.width, height: icon.size.height),
                              from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
                }
            }
        }
        super.drawBackground(forGlyphRange: glyphs, at: origin)
    }

    private func eachLine(of glyphs: NSRange, in container: NSTextContainer, _ body: @escaping (_ rect: NSRect, _ baseline: CGFloat) -> Void) {
        enumerateLineFragments(forGlyphRange: glyphs) { line, _, _, lineGlyphs, _ in
            let part = NSIntersectionRange(glyphs, lineGlyphs)
            guard part.length > 0 else { return }
            // `boundingRect` is too wide for English inside right-to-left text.
            var rect = NSRect.null
            self.enumerateEnclosingRects(forGlyphRange: part, withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0), in: container) { piece, _ in
                rect = rect.union(piece)
            }
            // The space after a chip is not a part of it.
            let last = self.characterIndexForGlyph(at: part.upperBound - 1)
            if let kern = self.textStorage?.attribute(.kern, at: last, effectiveRange: nil) as? CGFloat {
                rect.size.width -= kern
            }
            body(rect, line.minY + self.location(forGlyphAt: part.location).y)
        }
    }

    private func isRightToLeft(_ character: Int) -> Bool {
        (textStorage?.attribute(.paragraphStyle, at: character, effectiveRange: nil) as? NSParagraphStyle)?.baseWritingDirection == .rightToLeft
    }

    private static func mentionIcon() -> NSImage? {
        NSImage(systemSymbolName: "cube", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 12.zoomed, weight: .medium)
                .applying(.init(paletteColors: [NSColor(Palette.codeKeyword)])))
    }

    private static func icon(_ done: Bool) -> NSImage? {
        NSImage(systemSymbolName: done ? "checkmark.circle.fill" : "circle", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 13.zoomed, weight: .regular)
                .applying(done ? .init(paletteColors: [NSColor(Palette.onAccent), NSColor(Palette.success)]) : .init(paletteColors: [NSColor(Palette.textMuted)])))
    }
}

/// Makes the text for the views.
@MainActor
enum MarkdownStyle {
    /// Adds what Figma's line height has over the font's.
    static func spacing(_ font: NSFont, _ height: CGFloat) -> CGFloat {
        max(0, height.zoomed - NSLayoutManager().defaultLineHeight(for: font))
    }
    static func spacing(_ paragraph: Markdown.Paragraph) -> CGFloat {
        let font = Typeface.answer(heading: paragraph.heading)
        return spacing(font, paragraph.heading == 0 ? 22 : font.pointSize / Zoom.shared.scale * 1.5)
    }
    private static func traits(_ font: NSFont, _ span: Markdown.Span) -> NSFont {
        var result = font
        if span.bold { result = NSFontManager.shared.convert(result, toHaveTrait: .boldFontMask) }
        if span.italic { result = NSFontManager.shared.convert(result, toHaveTrait: .italicFontMask) }
        return result
    }

    static func inline(_ spans: [Markdown.Span], font: NSFont, color: Color, chip: Color = Palette.elevated) -> NSMutableAttributedString {
        let result = NSMutableAttributedString()
        let padding = ReadingTextView.chipPadding.zoomed
        for span in spans where !span.text.isEmpty {
            var attributes: [NSAttributedString.Key: Any] = [.font: traits(font, span), .foregroundColor: NSColor(color)]
            if span.struck { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
            if let link = span.link { attributes[.link] = link }
            if span.code && Theme.isTerminal {
                // Terminal colours code in a sentence, without a chip.
                attributes[.foregroundColor] = NSColor(Palette.focus)
            } else if span.code {
                attributes[.font] = traits(Typeface.code(font.pointSize / Zoom.shared.scale * 12 / 14), span)
                attributes[.chip] = NSColor(chip)
                if result.length > 0 {
                    let last = result.mutableString.rangeOfComposedCharacterSequence(at: result.length - 1)
                    let kern = result.attribute(.kern, at: last.location, effectiveRange: nil) as? CGFloat ?? 0
                    result.addAttribute(.kern, value: kern + padding, range: last)
                }
            }
            let start = result.length
            result.append(NSAttributedString(string: span.text, attributes: attributes))
            if span.code && !Theme.isTerminal {
                result.addAttribute(.kern, value: padding, range: result.mutableString.rangeOfComposedCharacterSequence(at: result.length - 1))
            }
            // A line of its own in the same paragraph.
            var from = start
            while from < result.length {
                let line = result.mutableString.range(of: "\n", range: NSRange(location: from, length: result.length - from))
                guard line.length > 0 else { break }
                result.replaceCharacters(in: line, with: "\u{2028}")
                result.addAttribute(.copied, value: "\n", range: NSRange(location: line.location, length: 1))
                from = line.location + 1
            }
        }
        return result
    }

    /// With the line break before it, unless it is the first.
    static func paragraph(_ paragraph: Markdown.Paragraph, after previous: Markdown.Paragraph?) -> NSAttributedString {
        let font = Typeface.answer(heading: paragraph.heading)
        let color = paragraph.done == false ? Palette.textMuted
            : paragraph.quoted || Theme.isTerminal && paragraph.isItem ? Palette.textSecondary : Palette.textPrimary
        let style = NSMutableParagraphStyle()
        style.lineSpacing = spacing(paragraph)
        let start = paragraph.indent.zoomed, text = (paragraph.indent + paragraph.gutter).zoomed
        style.headIndent = text
        style.firstLineHeadIndent = text
        if let previous {
            // The first item of a list, and the next ones.
            let inList = previous.isItem || previous.indent > 0 && !previous.quoted
            style.paragraphSpacingBefore = (!paragraph.isItem ? (paragraph.indent > 0 && inList && paragraph.quoted == previous.quoted ? 8 : 16) : !inList ? 12 : paragraph.done != nil ? 8 : 6).zoomed
        }

        let result = NSMutableAttributedString()
        let base: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor(color)]
        let muted = base.merging([.foregroundColor: NSColor(Palette.textMuted)]) { $1 }
        if let marker = paragraph.marker {
            style.tabStops = [NSTextTab(textAlignment: .natural, location: text)]
            style.firstLineHeadIndent = start + (paragraph.done != nil ? 4 : marker == .bullet ? 6 : 2).zoomed
            if let done = paragraph.done {
                result.append(NSAttributedString(string: done ? "✓" : "○", attributes: base.merging([.step: done, .foregroundColor: NSColor.clear]) { $1 }))
                result.append(NSAttributedString(string: "\t", attributes: base.merging([.copied: " "]) { $1 }))
                if case .number(let number) = marker { result.append(NSAttributedString(string: "\(number). ", attributes: muted)) }
            } else {
                if case .number(let number) = marker {
                    result.append(NSAttributedString(string: "\(number).", attributes: muted))
                } else {
                    result.append(NSAttributedString(string: Theme.isTerminal ? "-" : "•", attributes: Theme.isTerminal ? muted : base))
                }
                result.append(NSAttributedString(string: "\t", attributes: base.merging([.copied: " "]) { $1 }))
            }
        }
        result.append(inline(paragraph.spans, font: font, color: color))
        style.baseWritingDirection = TextDirection.of(paragraph.spans.filter { !$0.code }.map(\.text).joined())
        result.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: result.length))
        TextDirection.applyFont(to: result)
        if let previous {
            let tight = paragraph.isItem && previous.isItem
            result.insert(NSAttributedString(string: "\n", attributes: base.merging([.copied: tight ? "\n" : "\n\n"]) { $1 }), at: 0)
        }
        return result
    }

    static func code(_ text: String) -> NSAttributedString {
        let font = Typeface.code(12), style = NSMutableParagraphStyle()
        style.lineSpacing = spacing(font, 19)
        style.baseWritingDirection = .leftToRight
        return NSAttributedString(string: text, attributes: [.font: font, .paragraphStyle: style, .foregroundColor: NSColor(Palette.textPrimary)])
    }

    static func color(_ kind: CodeSyntax.Kind) -> NSColor {
        switch kind {
        case .comment: NSColor(Palette.textMuted)
        case .string: NSColor(Palette.success)
        case .number: NSColor(Palette.warning)
        case .keyword: NSColor(Palette.codeKeyword)
        case .function: NSColor(Palette.focus)
        }
    }
}

/// Neighbouring paragraphs, headings and list items in one text view.
private struct ParagraphsView: NSViewRepresentable {
    let paragraphs: [Markdown.Paragraph]
    let scale: CGFloat
    let style: String

    final class Coordinator {
        var style = ""
        var shown: [Markdown.Paragraph] = []
        /// Where each paragraph begins, with the line break before it.
        var starts: [Int] = []
        var scale: CGFloat = 0
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> ReadingTextView {
        let view = ReadingTextView.make(padding: ReadingTextView.chipPadding.zoomed)
        view.wraps = true
        return view
    }

    func updateNSView(_ view: ReadingTextView, context: Context) {
        view.isSelectable = context.environment.isEnabled // Not in a hidden tab.
        let state = context.coordinator
        guard let storage = view.textStorage, state.shown != paragraphs || state.scale != scale || state.style != style else { return }
        // Only what changed: usually the last paragraph.
        var same = 0
        if state.scale == scale, state.style == style {
            while same < min(state.shown.count, paragraphs.count), state.shown[same] == paragraphs[same] { same += 1 }
        }
        view.textContainer?.lineFragmentPadding = ReadingTextView.chipPadding.zoomed
        // As in Figma, a line's extra height is above and below it; the last line has none of its own.
        view.textContainerInset.height = (paragraphs.first.map(MarkdownStyle.spacing) ?? 0) / 2
        storage.beginEditing()
        if same < state.starts.count { storage.deleteCharacters(in: NSRange(location: state.starts[same], length: storage.length - state.starts[same])) }
        state.starts.removeSubrange(min(same, state.starts.count)...)
        for index in same..<paragraphs.count {
            state.starts.append(storage.length)
            storage.append(MarkdownStyle.paragraph(paragraphs[index], after: index > 0 ? paragraphs[index - 1] : nil))
        }
        storage.endEditing()
        (state.shown, state.scale, state.style) = (paragraphs, scale, style)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: ReadingTextView, context: Context) -> CGSize? {
        // SwiftUI also asks for the smallest and largest sizes.
        guard let width = proposal.width, width > 40, width.isFinite else { return CGSize(width: proposal.width == 0 ? 0 : 600.zoomed, height: 22.zoomed) }
        // The system draws at whole points, where the lines could break elsewhere than measured.
        let whole = width.rounded(.down)
        return CGSize(width: whole, height: nsView.size(width: whole).height)
    }
}

// MARK: Wide content

/// Scrolls sideways only. Everything else scrolls the chat.
final class SidewaysScrollView: NSScrollView {
    private var sideways = false
    /// Tells the table how much room it has.
    var onWidth: ((CGFloat) -> Void)?

    static func make(_ text: ReadingTextView) -> SidewaysScrollView {
        let view = SidewaysScrollView()
        view.drawsBackground = false
        view.hasHorizontalScroller = true
        view.autohidesScrollers = true
        view.verticalScrollElasticity = .none
        view.documentView = text
        return view
    }

    /// Also with a mouse, where the bar would otherwise take room from the text.
    override var scrollerStyle: NSScroller.Style { get { .overlay } set {} }

    override func scrollWheel(with event: NSEvent) {
        if event.phase == .began || (event.phase.isEmpty && event.momentumPhase.isEmpty) {
            sideways = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) && (documentView?.frame.width ?? 0) > contentSize.width
        }
        if sideways { super.scrollWheel(with: event) } else { nextResponder?.scrollWheel(with: event) }
    }

    override func layout() {
        super.layout()
        onWidth?(bounds.width)
        fit()
    }

    /// The text fills at least the visible part, so a selection can begin there.
    func fit() {
        guard let text = documentView as? ReadingTextView else { return }
        let size = text.size(width: nil), frame = NSSize(width: max(size.width, bounds.width), height: max(size.height, bounds.height))
        if text.frame.size != frame { text.setFrameSize(frame) }
    }
}

private struct CodeText: NSViewRepresentable {
    let text: String
    let language: String
    let scale: CGFloat

    final class Coordinator {
        var text = "", language = "", scale: CGFloat = 0
        /// Where the search for colours goes on when text is added.
        var position = 0
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> SidewaysScrollView { .make(.make()) }

    func updateNSView(_ view: SidewaysScrollView, context: Context) {
        (view.documentView as? ReadingTextView)?.isSelectable = context.environment.isEnabled
        let state = context.coordinator
        guard let textView = view.documentView as? ReadingTextView, let storage = textView.textStorage,
              state.text != text || state.language != language || state.scale != scale else { return }
        if state.language != language || state.scale != scale || !text.utf8.starts(with: state.text.utf8) { state.position = 0 }
        textView.textContainerInset = NSSize(width: 16.zoomed, height: 16.zoomed + MarkdownStyle.spacing(Typeface.code(12), 19) / 2)
        let from = state.position
        storage.beginEditing()
        storage.replaceCharacters(in: NSRange(location: from, length: storage.length - from),
                                  with: MarkdownStyle.code((text as NSString).substring(from: from)))
        if let syntax = CodeSyntax.named(language) {
            state.position = syntax.find(in: text, from: from) { storage.addAttribute(.foregroundColor, value: MarkdownStyle.color($0), range: $1) }
        } else {
            state.position = storage.length
        }
        storage.endEditing()
        (state.text, state.language, state.scale) = (text, language, scale)
        view.fit()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: SidewaysScrollView, context: Context) -> CGSize? {
        let size = (nsView.documentView as? ReadingTextView)?.size(width: nil) ?? .zero
        return CGSize(width: proposal.width.map { $0.isFinite ? $0 : size.width } ?? size.width, height: size.height)
    }
}

private struct TableView: NSViewRepresentable {
    let table: Markdown.Table
    let scale: CGFloat
    let style: String

    final class Coordinator {
        var style = ""
        var table: Markdown.Table?, scale: CGFloat = 0, width: CGFloat = 0
        var cells: [[NSAttributedString]] = []

        /// The columns depend on the room.
        /// ponytail: makes the whole table again for each new piece; keep the
        /// finished rows if tables of 100 rows and more are slow.
        @MainActor func show(in view: SidewaysScrollView, width: CGFloat) {
            guard let text = view.documentView as? ReadingTextView, let table, width > 40, width != self.width else { return }
            self.width = width
            text.textStorage?.setAttributedString(TableStyle.text(cells, table.columns, width: width))
            // The system does not draw all lines again when a row is added.
            text.needsDisplay = true
            view.fit()
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> SidewaysScrollView {
        let view = SidewaysScrollView.make(.make()), state = context.coordinator
        view.onWidth = { [weak view] in if let view { state.show(in: view, width: $0) } }
        return view
    }

    func updateNSView(_ view: SidewaysScrollView, context: Context) {
        (view.documentView as? ReadingTextView)?.isSelectable = context.environment.isEnabled
        let state = context.coordinator
        guard state.table != table || state.scale != scale || state.style != style else { return }
        let width = state.width
        (state.table, state.scale, state.style, state.width) = (table, scale, style, 0)
        state.cells = TableStyle.cells(table)
        state.show(in: view, width: width)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: SidewaysScrollView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 40, width.isFinite else { return CGSize(width: proposal.width == 0 ? 0 : 600.zoomed, height: 40.zoomed) }
        context.coordinator.show(in: nsView, width: width)
        return CGSize(width: width, height: (nsView.documentView as? ReadingTextView)?.size(width: nil).height ?? 0)
    }
}

@MainActor
enum TableStyle {
    private static let padding = NSSize(width: 16, height: 10)

    static func cells(_ table: Markdown.Table) -> [[NSAttributedString]] {
        table.rows.enumerated().map { row, cells in
            cells.enumerated().map { column, spans in
                let risk = row == 0 ? nil : risk(plain(spans), under: plain(table.rows[0][column]))
                return MarkdownStyle.inline(spans, font: Typeface.text(13, row == 0 || risk != nil ? .medium : .regular),
                                     color: row == 0 ? Palette.textMuted : risk ?? (column == 0 ? Palette.textPrimary : Palette.textSecondary),
                                     chip: Palette.popoverBackground)
            }
        }
    }

    private static func plain(_ spans: [Markdown.Span]) -> String {
        spans.map(\.text).joined().trimmingCharacters(in: .whitespaces).lowercased()
    }

    /// The colour of a level in a column about risk. Elsewhere "High" can be good.
    nonisolated static func risk(_ level: String, under header: String) -> Color? {
        guard ["risk", "severity", "priority", "impact"].contains(header) else { return nil }
        return switch level {
        case "critical", "high": Palette.error
        case "medium": Palette.warning
        default: nil
        }
    }

    /// Without the padding. Spare room goes to the first column, as in Figma. In
    /// a small one, the widest columns wrap, but stay readable; then it scrolls.
    nonisolated static func widths(_ natural: [CGFloat], room: CGFloat, least: CGFloat) -> [CGFloat] {
        let total = natural.reduce(0, +)
        if total <= room { return natural.enumerated().map { $0 == 0 ? $1 + room - total : $1 } }
        var cap = room, left = room
        for (index, width) in natural.sorted().enumerated() {
            cap = left / CGFloat(natural.count - index)
            if width > cap { break }
            left -= width
        }
        return natural.map { min($0, max(cap.rounded(.down), least)) }
    }

    static func text(_ cells: [[NSAttributedString]], _ columns: [Markdown.Table.Alignment], width: CGFloat) -> NSAttributedString {
        let padding = NSSize(width: padding.width.zoomed, height: padding.height.zoomed)
        let natural = columns.indices.map { column in cells.map { ceil($0[column].size().width) + 1 }.max() ?? 0 }
        let room = width - 2 * padding.width * CGFloat(columns.count)
        // Figma's columns are at least 112 points wide with their padding, where there is room.
        let wide = natural.map { max($0, 80.zoomed) }
        let widths = widths(wide.reduce(0, +) <= room ? wide : natural, room: room, least: 160.zoomed)
        let grid = NSTextTable(), result = NSMutableAttributedString()
        grid.numberOfColumns = columns.count
        grid.layoutAlgorithm = .fixedLayoutAlgorithm
        for (row, line) in cells.enumerated() {
            for (column, cell) in line.enumerated() {
                let block = NSTextTableBlock(table: grid, startingRow: row, rowSpan: 1, startingColumn: column, columnSpan: 1)
                block.setContentWidth(widths[column], type: .absoluteValueType)
                block.setWidth(padding.width, type: .absoluteValueType, for: .padding, edge: .minX)
                block.setWidth(padding.width, type: .absoluteValueType, for: .padding, edge: .maxX)
                block.setWidth(padding.height, type: .absoluteValueType, for: .padding, edge: .minY)
                block.setWidth(padding.height, type: .absoluteValueType, for: .padding, edge: .maxY)
                if row > 0 {
                    block.setWidth(1, type: .absoluteValueType, for: .border, edge: .minY)
                    block.setBorderColor(NSColor(Palette.border))
                }
                let style = NSMutableParagraphStyle()
                style.textBlocks = [block]
                style.alignment = switch columns[column] { case .left: .left; case .center: .center; case .right: .right }
                style.lineSpacing = max(0, 19.5.zoomed - NSLayoutManager().defaultLineHeight(for: Typeface.text(13)))
                let text = NSMutableAttributedString(attributedString: cell)
                text.append(NSAttributedString(string: "\n", attributes: [.font: Typeface.text(13), .copied: column < line.count - 1 ? "\t" : "\n"]))
                text.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: text.length))
                TextDirection.apply(to: text)
                result.append(text)
            }
        }
        // Without this, an empty line follows the table.
        if result.length > 0 { result.deleteCharacters(in: NSRange(location: result.length - 1, length: 1)) }
        return result
    }
}
