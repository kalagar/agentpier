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
    /// Read when the view is made, so a theme switch updates the text view.
    var style = Theme.Choice.shared.style

    private var font: NSFont { chat == nil ? Theme.Typeface.prompt : Theme.Typeface.message }
    private var lineSpacing: CGFloat { chat == nil ? 3 * scale : 0 }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let textView = PromptTextView()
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
        textView.string = text
        if chat != nil { textView.moveToEndOfDocument(nil) }
        context.coordinator.applyScale(to: textView)

        let scroll = chat == nil ? NSScrollView() : GrowingScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.borderType = .noBorder
        scroll.documentView = textView
        context.coordinator.textView = textView
        // Restored tabs appear hidden, and typing must not end up in one.
        let hidden = !context.environment.isEnabled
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
        if textView.string != text, !textView.hasMarkedText() {
            textView.string = text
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

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: PromptEditor
        weak var textView: PromptTextView?
        var lastFocusToken: Int
        private(set) var scale: CGFloat = 0
        private(set) var style = Theme.Style.standard
        /// Of a running chat. Other text views share the window's.
        let undoManager = UndoManager()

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
        }

        func textDidChange(_ notification: Notification) {
            guard let textView else { return }
            parent.text = textView.string
            self.textView?.onMark?()
            recalculateHeight()
        }

        func textViewDidChangeSelection(_ notification: Notification) {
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
                coordinator.registerUndo(to: textView.string, in: textView)
                coordinator.replace(with: text, in: textView)
                coordinator.parent.text = text
            }
        }

        private func replace(with text: String, in textView: NSTextView) {
            textView.string = text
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

    /// Plain text only, or files and images.
    override func paste(_ sender: Any?) {
        guard let onFiles, isEditable, case let found = Attachment.pasted(from: clipboard), !found.isEmpty else { return pasteAsPlainText(sender) }
        onFiles(found)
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
