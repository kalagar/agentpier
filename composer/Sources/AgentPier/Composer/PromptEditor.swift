import SwiftUI
import AppKit

/// Multiline prompt input that grows with its content up to `maxHeight`.
/// Return submits; ⌘Return adds a line; Escape cancels; Tab moves focus.
/// In a running chat, `chat` decides about Return, Escape and Tab.
struct PromptEditor: NSViewRepresentable {
    /// The message box of a running chat.
    struct Chat {
        var label: String
        /// Return, unless a modifier key or the input method takes it.
        var onReturn: () -> Void
        var onEscape: () -> Void
        /// What Tab types, if anything.
        var completion: () -> String?
        var onArrow: (_ up: Bool) -> Session.Recall
        /// An accent or dictation is in progress. It is not in `text` yet.
        @Binding var composing: Bool
    }

    /// In the workspace, a message takes files and mentions.
    struct Files {
        var add: @MainActor ([Attachment.Source]) -> Void
        /// Files are over the text.
        @Binding var targeted: Bool
        let link: EditorLink
    }

    @Binding var text: String
    @Binding var height: CGFloat
    @Binding var isFocused: Bool
    var scale: CGFloat
    var accent: NSColor
    var focusToken: Int
    var onSubmit: () -> Void
    var onCancel: () -> Void
    var chat: Chat?
    var files: Files?
    /// Off where the box gets the keyboard only on request.
    var takesFocus = true
    /// Read when the view is made, so a theme switch updates the text view.
    var style = Theme.Choice.shared.typeKey
    /// Read when the view is made, so a newly listed skill is marked.
    var mentions = SuggestionUpdates.shared.words

    private var font: NSFont { chat == nil ? Theme.Typeface.prompt : Theme.Typeface.message }
    private var lineSpacing: CGFloat { chat == nil ? 3 * scale : 0 }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let textView = PromptTextView()
        textView.textContainer?.replaceLayoutManager(ReadingLayoutManager())
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.allowsUndo = true
        textView.importsGraphics = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        // Typos get a red line and suggestions on right-click; the text is never changed on its own.
        textView.isContinuousSpellCheckingEnabled = true
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.textColor = NSColor(Theme.Palette.textPrimary)
        textView.insertionPointColor = accent
        textView.drawsBackground = false
        textView.textContainerInset = .zero
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = true
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.selectedTextAttributes = [.backgroundColor: NSColor(Theme.Palette.selection)]
        if let chat {
            textView.setAccessibilityLabel(chat.label)
            textView.onWidthChange = { context.coordinator.recalculateHeight() }
            textView.onMark = { [weak textView] in
                guard let textView, let chat = context.coordinator.parent.chat, chat.composing != textView.hasMarkedText() else { return }
                chat.composing = textView.hasMarkedText()
            }
        } else {
            textView.setAccessibilityLabel("Prompt")
            textView.setAccessibilityHelp("Optional initial prompt. Return starts the session. Command-Return adds a line.")
        }
        connectFiles(textView, context.coordinator)
        textView.onCancel = { context.coordinator.parent.onCancel() }
        textView.onFocusChange = { focused in
            DispatchQueue.main.async { context.coordinator.parent.isFocused = focused }
        }
        context.coordinator.applyScale(to: textView)
        context.coordinator.load(text, into: textView)
        if chat != nil { textView.moveToEndOfDocument(nil) }

        let scroll = chat == nil ? NSScrollView() : GrowingScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.borderType = .noBorder
        scroll.documentView = textView
        context.coordinator.textView = textView
        // Restored tabs appear hidden, and typing must not end up in one.
        let hidden = !context.environment.isEnabled || !takesFocus
        DispatchQueue.main.async {
            if !hidden { textView.window?.makeFirstResponder(textView) }
            context.coordinator.recalculateHeight()
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = context.coordinator.textView else { return }
        connectFiles(textView, context.coordinator)
        // An accent in progress is not in `text` yet and must not be reset.
        if context.coordinator.markdown != text, !textView.hasMarkedText() {
            context.coordinator.load(text, into: textView)
            if chat != nil {
                context.coordinator.undoManager.removeAllActions() // They belong to the old text.
                textView.moveToEndOfDocument(nil)
            }
            context.coordinator.recalculateHeight()
        }
        // A hidden tab must not take keys, nor a chat that has ended.
        if chat != nil { textView.isEditable = context.environment.isEnabled; textView.isSelectable = textView.isEditable }
        let enabled = context.environment.isEnabled
        if files != nil, textView.takesDrops != enabled {
            textView.takesDrops = enabled
            textView.updateDragTypeRegistration()
        }
        if context.coordinator.scale != scale || context.coordinator.style != style {
            context.coordinator.applyScale(to: textView)
            context.coordinator.recalculateHeight()
        }
        textView.insertionPointColor = accent
        if context.coordinator.mentions != mentions { context.coordinator.recalculateHeight() }
        if context.coordinator.lastFocusToken != focusToken {
            context.coordinator.lastFocusToken = focusToken
            DispatchQueue.main.async {
                if textView.isEditable, enabled { textView.window?.makeFirstResponder(textView) }
            }
        }
    }

    /// Again on each update: the chosen account decides if a message takes files.
    private func connectFiles(_ textView: PromptTextView, _ coordinator: Coordinator) {
        files?.link.textView = textView
        guard (files != nil) != (textView.onFiles != nil) else { return }
        if files != nil {
            textView.onFiles = { [weak coordinator] in coordinator?.parent.files?.add($0) }
            textView.onTarget = { [weak coordinator] in coordinator?.parent.files?.targeted = $0 }
        } else {
            textView.onFiles = nil
            textView.onTarget = nil
            textView.unregisterDraggedTypes() // The text view's own are added again below.
        }
        textView.updateDragTypeRegistration()
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: PromptEditor
        weak var textView: PromptTextView?
        var lastFocusToken: Int
        private(set) var scale: CGFloat = 0
        private(set) var style = ""
        private(set) var mentions: Set<String> = []
        /// Of a running chat. Other text views share the window's.
        let undoManager = UndoManager()
        /// What the box shows, as `text` holds it.
        private(set) var markdown = ""

        /// Where a dictation started: what was selected then, and the live words after it.
        private var dictation: (selected: NSRange, words: NSRange)?
        private var writingDictation = false

        init(_ parent: PromptEditor) {
            self.parent = parent
            self.lastFocusToken = parent.focusToken
        }

        /// Changes only how the text looks: the cursor, the selection and an
        /// accent in progress stay.
        func applyScale(to textView: NSTextView) {
            (scale, style) = (parent.scale, parent.style)
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = parent.lineSpacing
            let style: [NSAttributedString.Key: Any] = [.font: parent.font, .paragraphStyle: paragraph]
            textView.defaultParagraphStyle = paragraph
            textView.typingAttributes = style.merging([.foregroundColor: NSColor(Theme.Palette.textPrimary)]) { $1 }
            guard let storage = textView.textStorage else { return }
            storage.addAttributes(style, range: NSRange(location: 0, length: storage.length))
            storage.enumerateAttribute(.boxLink, in: NSRange(location: 0, length: storage.length)) { link, range, _ in
                if let link = link as? BoxLink { storage.addAttributes(MessageLinks.style(link), range: range) }
            }
        }

        /// Shows a draft, with its links as links.
        func load(_ text: String, into textView: NSTextView) {
            markdown = text
            let heard = dictation.map { (textView.string as NSString).substring(with: $0.words) } ?? ""
            textView.textStorage?.setAttributedString(MessageLinks.attributedString(text, attributes: textView.typingAttributes))
            // A draft rewritten from outside can still hold the live words.
            let found = (textView.string as NSString).range(of: heard, options: .backwards)
            if found.length > 0 { dictation = (NSRange(location: found.location, length: 0), found) }
        }

        /// Without what a link adds.
        private func plain(_ attributes: [NSAttributedString.Key: Any]) -> [NSAttributedString.Key: Any] {
            var attributes = attributes
            for key in [.boxLink, .underlineStyle, .toolTip, .mention, .kern] as [NSAttributedString.Key] { attributes[key] = nil }
            attributes[.foregroundColor] = NSColor(Theme.Palette.textPrimary)
            return attributes
        }

        /// Typing inside a link, or over a part of one, keeps the link. Typing
        /// before or after it is plain. A plain text view does not ask about this.
        private func setTypingLink(in textView: NSTextView) {
            let range = textView.selectedRange()
            guard let storage = textView.textStorage, range.upperBound <= storage.length else { return }
            var attributes = plain(textView.typingAttributes)
            let first = range.length == 0 ? range.location - 1 : range.location
            var whole = NSRange()
            if first >= 0, first < storage.length,
               let link = storage.attribute(.boxLink, at: first, longestEffectiveRange: &whole,
                                            in: NSRange(location: 0, length: storage.length)) as? BoxLink,
               range.length == 0 ? range.location < whole.upperBound : range.upperBound <= whole.upperBound {
                attributes.merge(MessageLinks.style(link)) { $1 }
            }
            textView.typingAttributes = attributes
        }

        func textDidChange(_ notification: Notification) {
            guard let textView, let storage = textView.textStorage else { return }
            // Making or undoing a link can leave the same words selected.
            if !textView.hasMarkedText() { setTypingLink(in: textView) }
            markdown = MessageLinks.markdown(of: storage, in: NSRange(location: 0, length: storage.length))
            parent.text = markdown
            self.textView?.onMark?()
            recalculateHeight()
        }

        var isDictating: Bool { dictation != nil }

        func beginDictation() {
            guard let textView, let storage = textView.textStorage else { return }
            endDictation()
            let selected = textView.selectedRange()
            dictation = (selected, NSRange(location: selected.upperBound, length: 0))
            NotificationCenter.default.addObserver(
                self, selector: #selector(textWasEdited), name: NSTextStorage.willProcessEditingNotification, object: storage)
        }

        /// Puts the words heard so far in place of the ones before. No Undo step,
        /// and the ones from before no longer fit the text.
        func showDictation(_ text: String) {
            guard var current = dictation, let textView, let storage = textView.textStorage,
                  !textView.hasMarkedText(), current.words.upperBound <= storage.length,
                  (storage.string as NSString).substring(with: current.words) != text else { return }
            let old = current.words, cursor = textView.selectedRange()
            let new = NSRange(location: old.location, length: text.utf16.count)
            let delta = new.length - old.length
            undoManager(for: textView)?.removeAllActions()
            writingDictation = true
            storage.replaceCharacters(in: old, with: NSAttributedString(string: text, attributes: plain(textView.typingAttributes)))
            current.words = new
            dictation = current
            // A cursor at the end of the words moves with them; another stays by its text.
            textView.setSelectedRange(cursor.length == 0 && cursor.location == old.upperBound
                ? NSRange(location: new.upperBound, length: 0)
                : Self.range(cursor, afterEditing: new, by: delta))
            textView.didChangeText()
            writingDictation = false
        }

        /// Takes the live words out. Returns what was selected when it started.
        @discardableResult
        func endDictation() -> NSRange? {
            guard dictation != nil else { return nil }
            textView?.unmarkText()
            showDictation("")
            defer { dictation = nil }
            NotificationCenter.default.removeObserver(self, name: NSTextStorage.willProcessEditingNotification, object: nil)
            return dictation?.selected
        }

        /// Typing elsewhere in the box moves the place of the dictation.
        @objc private func textWasEdited(_ notification: Notification) {
            guard !writingDictation, let current = dictation, let storage = notification.object as? NSTextStorage,
                  storage.editedMask.contains(.editedCharacters) else { return }
            let edited = storage.editedRange, delta = storage.changeInLength
            dictation = (Self.range(current.selected, afterEditing: edited, by: delta),
                         Self.range(current.words, afterEditing: edited, by: delta))
        }

        /// Where `range` is after an edit that left `edited` and added `delta` characters.
        static func range(_ range: NSRange, afterEditing edited: NSRange, by delta: Int) -> NSRange {
            let old = NSRange(location: edited.location, length: edited.length - delta)
            if old.upperBound <= range.location { return NSRange(location: range.location + delta, length: range.length) }
            if old.location >= range.upperBound { return range }
            // All of it was replaced, as when the draft is loaded again.
            if old.location <= range.location, old.upperBound >= range.upperBound {
                return NSRange(location: edited.upperBound, length: 0)
            }
            return NSRange(location: min(range.location, edited.location), length: max(0, range.length + delta))
        }

        func insertDictation(_ text: String, send: Bool) -> Bool {
            guard let textView, !textView.hasMarkedText(),
                  textView.window == nil || textView.isEditable else { return false }
            // The text goes where the dictation started. A cursor the user moved stays.
            let followed = dictation.map { textView.selectedRange() == NSRange(location: $0.words.upperBound, length: 0) } ?? true
            let place = endDictation()
            let cursor = textView.selectedRange()
            if let place, place.upperBound <= textView.string.utf16.count { textView.setSelectedRange(place) }
            let replaced = textView.selectedRange()
            defer {
                if !followed {
                    let new = NSRange(location: replaced.location, length: text.utf16.count)
                    let kept = Self.range(cursor, afterEditing: new, by: new.length - replaced.length)
                    if kept.upperBound <= textView.string.utf16.count { textView.setSelectedRange(kept) }
                }
            }
            if textView.window != nil {
                textView.insertText(text, replacementRange: textView.selectedRange())
            } else {
                // Open tabs keep their editor off-window when another tab is shown.
                guard let storage = textView.textStorage else { return false }
                let selection = textView.selectedRange()
                let range = selection.location <= storage.length && selection.length <= storage.length - selection.location
                    ? selection : NSRange(location: storage.length, length: 0)
                if parent.chat != nil { registerUndo(to: markdown, in: textView) }
                storage.replaceCharacters(in: range, with: NSAttributedString(string: text, attributes: textView.typingAttributes))
                textView.setSelectedRange(NSRange(location: range.location + text.utf16.count, length: 0))
                textView.didChangeText()
            }
            if send { _ = self.textView(textView, doCommandBy: #selector(NSResponder.insertNewline(_:))) }
            return true
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            if let textView = notification.object as? NSTextView, !textView.hasMarkedText() { setTypingLink(in: textView) }
            guard let link = parent.files?.link else { return }
            // Later, because this also happens while SwiftUI updates the view.
            DispatchQueue.main.async { [weak textView] in
                guard let textView else { return }
                let range = textView.selectedRange(), cursor = range.length == 0 && !textView.hasMarkedText() ? range.location : nil
                if link.cursor != cursor { link.cursor = cursor }
            }
        }

        func recalculateHeight() {
            guard let textView, let container = textView.textContainer,
                  let layout = textView.layoutManager else { return }
            // Every change of the text comes through here.
            if !textView.hasMarkedText(), let storage = textView.textStorage {
                TextDirection.apply(to: storage)
                Mentions.apply(to: storage)
                mentions = parent.mentions
                // An empty box does not keep the direction of the text that was in it.
                if storage.length == 0, let style = textView.defaultParagraphStyle { textView.typingAttributes[.paragraphStyle] = style }
            }
            layout.ensureLayout(for: container)
            let used = layout.usedRect(for: container).height
            let lineHeight = layout.defaultLineHeight(for: parent.font) + parent.lineSpacing
            let measured = max(used, lineHeight).rounded(.up)
            if abs(parent.height - measured) > 0.5 {
                DispatchQueue.main.async { self.parent.height = measured }
            }
        }

        func undoManager(for view: NSTextView) -> UndoManager? {
            parent.chat == nil ? view.window?.undoManager : undoManager
        }

        /// Puts an earlier message in the empty field, or the next one in its
        /// place. One Undo takes back all of them.
        private func show(_ text: String, in textView: NSTextView) {
            if textView.string.isEmpty { registerUndo(to: "", in: textView) }
            replace(with: text, in: textView)
        }

        private func registerUndo(to text: String, in textView: NSTextView) {
            textView.breakUndoCoalescing()
            undoManager.registerUndo(withTarget: self) { [weak textView] coordinator in
                guard let textView else { return }
                coordinator.registerUndo(to: coordinator.markdown, in: textView)
                coordinator.replace(with: text, in: textView)
                coordinator.parent.text = text
            }
        }

        private func replace(with text: String, in textView: NSTextView) {
            load(text, into: textView)
            textView.moveToEndOfDocument(nil)
            recalculateHeight()
        }

        /// The keys of a running chat; false leaves them to the text view.
        private func perform(_ selector: Selector, for chat: Chat, in textView: NSTextView) -> Bool {
            switch selector {
            case #selector(NSResponder.insertNewline(_:)):
                chat.onReturn()
            case #selector(NSResponder.cancelOperation(_:)), #selector(NSResponder.complete(_:)):
                chat.onEscape()
            case #selector(NSResponder.insertTab(_:)):
                guard let text = chat.completion() else { return false }
                textView.insertText(text, replacementRange: textView.selectedRange())
            case #selector(NSResponder.moveUp(_:)), #selector(NSResponder.moveDown(_:)):
                switch chat.onArrow(selector == #selector(NSResponder.moveUp(_:))) {
                case .moveCursor: return false
                case .stay: break
                case .show(let text):
                    show(text, in: textView)
                    if NSWorkspace.shared.isVoiceOverEnabled {
                        AccessibilityNotification.Announcement(text.isEmpty ? chat.label : text).post()
                    }
                }
            default:
                return false
            }
            return true
        }

        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            if let chat = parent.chat, !textView.hasMarkedText(), perform(selector, for: chat, in: textView) { return true }
            switch selector {
            case #selector(NSResponder.insertNewline(_:)) where parent.chat == nil && !textView.hasMarkedText():
                parent.onSubmit(); return true
            case #selector(NSResponder.insertTab(_:)):
                textView.window?.selectNextKeyView(nil); return true
            case #selector(NSResponder.insertBacktab(_:)):
                textView.window?.selectPreviousKeyView(nil); return true
            case #selector(NSResponder.cancelOperation(_:)), #selector(NSResponder.complete(_:)):
                parent.onCancel(); return true
            default:
                return false
            }
        }
    }
}

/// The text scrolls to the cursor before the box has grown to its new height, so
/// this places it again: from the first line if all fits, else at the cursor.
private final class GrowingScrollView: NSScrollView {
    override func setFrameSize(_ size: NSSize) {
        let changed = size.height != frame.height
        super.setFrameSize(size)
        guard changed, let text = documentView as? NSTextView else { return }
        contentView.scroll(to: contentView.constrainBoundsRect(contentView.bounds).origin)
        text.scrollRangeToVisible(text.selectedRange())
        reflectScrolledClipView(contentView)
    }
}

final class PromptTextView: NSTextView {
    private static let boxLinkPasteboardType = NSPasteboard.PasteboardType("com.agentpier.box-link")
    private struct BoxLinkPasteboardItem: Codable {
        let markdown: String
        let identifiers: [UUID]
    }

    var onCancel: (() -> Void)?
    var onFocusChange: ((Bool) -> Void)?
    var onMark: (() -> Void)?
    var onWidthChange: (() -> Void)?

    override func setFrameSize(_ size: NSSize) {
        let changed = size.width != frame.width
        super.setFrameSize(size)
        if changed { onWidthChange?() }
    }

    override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
        onMark?()
    }

    override func unmarkText() {
        super.unmarkText()
        onMark?()
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // Every text view in the window gets this call, those of hidden tabs too.
        if window?.firstResponder === self,
           // The keypad's Enter also carries a keypad flag.
           event.modifierFlags.intersection([.command, .shift, .option, .control]) == .command,
           event.keyCode == 36 || event.keyCode == 76 {
            if !hasMarkedText() { insertNewlineIgnoringFieldEditor(nil) }
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func becomeFirstResponder() -> Bool {
        let ok = super.becomeFirstResponder()
        if ok { onFocusChange?(true) }
        return ok
    }

    override func resignFirstResponder() -> Bool {
        let ok = super.resignFirstResponder()
        if ok { onFocusChange?(false) }
        return ok
    }

    /// Set where a message takes files.
    var onFiles: (@MainActor ([Attachment.Source]) -> Void)?
    var onTarget: ((Bool) -> Void)?
    /// Off in a hidden tab, which would take them from the one in front.
    var takesDrops = true
    /// Changed only by the self-check.
    var clipboard = NSPasteboard.general

    /// Files and images, a link onto selected words, or else plain text.
    override func paste(_ sender: Any?) {
        if let onFiles, isEditable, case let found = Attachment.pasted(from: clipboard), !found.isEmpty { return onFiles(found) }
        if clipboard.availableType(from: [Self.boxLinkPasteboardType]) == Self.boxLinkPasteboardType,
           readSelection(from: clipboard, type: Self.boxLinkPasteboardType) { return }
        if !makeLink() { pasteAsPlainText(sender) }
    }

    private var linkUndo: UndoManager?

    /// Undo crashes on a step whose target is gone.
    deinit { MainActor.assumeIsolated { linkUndo?.removeAllActions(withTarget: self) } }

    /// With one web address on the clipboard and words of one line selected,
    /// the words lead there. False where that is not so.
    func makeLink() -> Bool {
        guard isEditable, !hasMarkedText(), selectedRanges.count == 1, let textStorage,
              let address = clipboard.string(forType: .string).flatMap(MessageLinks.address) else { return false }
        var range = selectedRange()
        let words = textStorage.mutableString.substring(with: range)
        guard !words.allSatisfy(\.isWhitespace), !words.contains(where: \.isNewline) else { return false }
        // Words of a link give that whole link the new address.
        var whole = NSRange()
        if textStorage.attribute(.boxLink, at: range.location, longestEffectiveRange: &whole,
                                 in: NSRange(location: 0, length: textStorage.length)) != nil,
           range.upperBound <= whole.upperBound { range = whole }
        let linked = NSMutableAttributedString(attributedString: textStorage.attributedSubstring(from: range))
        let all = NSRange(location: 0, length: linked.length)
        // In code the link would reach the agent as text, so the address is pasted as it is.
        // A trial with an address that no text holds: positions in the written
        // Markdown differ from those in the box where it has a typed link.
        let probe = "https://agentpier.invalid/\(UUID().uuidString)"
        let trial = NSMutableAttributedString(attributedString: textStorage)
        linked.addAttributes(MessageLinks.style(BoxLink(probe)), range: all)
        trial.replaceCharacters(in: range, with: linked)
        let written = MessageLinks.markdown(of: trial, in: NSRange(location: 0, length: trial.length))
        guard MessageLinks.read(written).links.contains(where: { $0.address == probe }) else { return false }
        linked.addAttributes(MessageLinks.style(BoxLink(address)), range: all)
        breakUndoCoalescing()
        replaceStyle(in: range, with: linked)
        breakUndoCoalescing()
        return true
    }

    /// The same characters with other attributes, as one Undo step.
    private func replaceStyle(in range: NSRange, with text: NSAttributedString) {
        guard let textStorage, range.upperBound <= textStorage.length else { return }
        let old = textStorage.attributedSubstring(from: range)
        linkUndo = undoManager
        linkUndo?.registerUndo(withTarget: self) { view in
            MainActor.assumeIsolated { view.replaceStyle(in: range, with: old) }
        }
        textStorage.replaceCharacters(in: range, with: text)
        didChangeText()
    }

    private var selectionHasLinks: Bool {
        guard let textStorage else { return false }
        return selectedRanges.contains { !MessageLinks.links(of: textStorage, in: $0.rangeValue).isEmpty }
    }

    override var writablePasteboardTypes: [NSPasteboard.PasteboardType] {
        var types = super.writablePasteboardTypes
        if selectionHasLinks { types.insert(Self.boxLinkPasteboardType, at: 0) }
        return types
    }

    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] {
        [Self.boxLinkPasteboardType] + super.readablePasteboardTypes
    }

    override var acceptableDragTypes: [NSPasteboard.PasteboardType] {
        [Self.boxLinkPasteboardType] + super.acceptableDragTypes
    }

    /// A copied link takes its address along and keeps its box formatting on return.
    override func writeSelection(to pasteboard: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool {
        let ranges = selectedRanges.map(\.rangeValue)
        if type == Self.boxLinkPasteboardType {
            guard let textStorage else { return false }
            let links = ranges.flatMap { MessageLinks.links(of: textStorage, in: $0) }
            guard !links.isEmpty else { return false }
            let item = BoxLinkPasteboardItem(
                markdown: ranges.map { MessageLinks.markdown(of: textStorage, in: $0) }.joined(separator: "\n"),
                identifiers: links.compactMap(\.identifier)
            )
            guard links.count == item.identifiers.count, let data = try? JSONEncoder().encode(item) else { return false }
            return pasteboard.setData(data, forType: type)
        }
        // A plain text view has only text types, and not always under their new name.
        guard writablePasteboardTypes.contains(type), let textStorage,
              ranges.contains(where: { !MessageLinks.links(of: textStorage, in: $0).isEmpty }) else {
            return super.writeSelection(to: pasteboard, type: type)
        }
        return pasteboard.setString(ranges.map { MessageLinks.markdown(of: textStorage, in: $0) }.joined(separator: "\n"), forType: type)
    }

    override func readSelection(from pasteboard: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool {
        guard type == Self.boxLinkPasteboardType,
              let data = pasteboard.data(forType: type),
              let item = try? JSONDecoder().decode(BoxLinkPasteboardItem.self, from: data),
              !MessageLinks.read(item.markdown).links.isEmpty else {
            return super.readSelection(from: pasteboard, type: type)
        }
        let text = MessageLinks.attributedString(
            item.markdown,
            attributes: typingAttributes,
            identifiers: item.identifiers
        )
        insertText(text, replacementRange: selectedRange())
        return true
    }

    /// Without text on the clipboard, the text view would turn Paste off.
    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        if item.action == #selector(paste(_:)), onFiles != nil, isEditable, Attachment.canTake(clipboard) { return true }
        return super.validateUserInterfaceItem(item)
    }

    /// The text view would type the path of a dropped file.
    private func takesFiles(_ drag: any NSDraggingInfo) -> Bool { onFiles != nil && isEditable && Attachment.canTake(drag.draggingPasteboard) }

    override func updateDragTypeRegistration() {
        guard takesDrops else { return unregisterDraggedTypes() }
        super.updateDragTypeRegistration()
        if onFiles != nil, isEditable { registerForDraggedTypes(acceptableDragTypes + Attachment.dropTypes) }
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        guard takesFiles(sender) else { return super.draggingEntered(sender) }
        onTarget?(true)
        return .copy
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        takesFiles(sender) ? .copy : super.draggingUpdated(sender)
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        onTarget?(false)
        super.draggingExited(sender)
    }

    override func prepareForDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        takesFiles(sender) || super.prepareForDragOperation(sender)
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        guard takesFiles(sender), let onFiles else { return super.performDragOperation(sender) }
        onTarget?(false)
        return Attachment.dropped(from: sender.draggingPasteboard, onFiles)
    }

    override func concludeDragOperation(_ sender: (any NSDraggingInfo)?) {
        onTarget?(false)
        if let sender, takesFiles(sender) { return }
        super.concludeDragOperation(sender)
    }
}
