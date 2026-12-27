import SwiftUI
import AppKit

/// Multiline prompt input that grows with its content up to `maxHeight`.
/// Return inserts a newline; ⌘Return submits; Escape cancels; Tab moves focus.
struct PromptEditor: NSViewRepresentable {
    @Binding var text: String
    @Binding var height: CGFloat
    @Binding var isFocused: Bool
    var scale: CGFloat
    var accent: NSColor
    var focusToken: Int
    var onSubmit: () -> Void
    var onCancel: () -> Void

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
        textView.setAccessibilityLabel("Prompt")
        textView.setAccessibilityHelp("Optional initial prompt. Command-Return starts the session.")
        textView.onSubmit = { context.coordinator.parent.onSubmit() }
        textView.onCancel = { context.coordinator.parent.onCancel() }
        textView.onFocusChange = { focused in
            DispatchQueue.main.async { context.coordinator.parent.isFocused = focused }
        }
        textView.string = text
        context.coordinator.applyScale(to: textView)

        let scroll = NSScrollView()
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
        // An accent in progress is not in `text` yet and must not be reset.
        if textView.string != text, !textView.hasMarkedText() {
            textView.string = text
            context.coordinator.recalculateHeight()
        }
        if context.coordinator.scale != scale {
            context.coordinator.applyScale(to: textView)
            context.coordinator.recalculateHeight()
        }
        textView.insertionPointColor = accent
        if context.coordinator.lastFocusToken != focusToken {
            context.coordinator.lastFocusToken = focusToken
            DispatchQueue.main.async { textView.window?.makeFirstResponder(textView) }
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: PromptEditor
        weak var textView: PromptTextView?
        var lastFocusToken: Int
        private(set) var scale: CGFloat = 0

        init(_ parent: PromptEditor) {
            self.parent = parent
            self.lastFocusToken = parent.focusToken
        }

        /// Changes only how the text looks: the cursor, the selection and an
        /// accent in progress stay.
        func applyScale(to textView: NSTextView) {
            scale = parent.scale
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = 3 * scale
            let style: [NSAttributedString.Key: Any] = [.font: Theme.Typeface.prompt, .paragraphStyle: paragraph]
            textView.defaultParagraphStyle = paragraph
            textView.typingAttributes = style.merging([.foregroundColor: NSColor(Theme.Palette.textPrimary)]) { $1 }
            guard let storage = textView.textStorage else { return }
            storage.addAttributes(style, range: NSRange(location: 0, length: storage.length))
        }

        func textDidChange(_ notification: Notification) {
            guard let textView else { return }
            parent.text = textView.string
            recalculateHeight()
        }

        func recalculateHeight() {
            guard let textView, let container = textView.textContainer,
                  let layout = textView.layoutManager else { return }
            layout.ensureLayout(for: container)
            let used = layout.usedRect(for: container).height
            let lineHeight = layout.defaultLineHeight(for: Theme.Typeface.prompt) + 3 * scale
            let measured = max(used, lineHeight).rounded(.up)
            if abs(parent.height - measured) > 0.5 {
                DispatchQueue.main.async { self.parent.height = measured }
            }
        }

        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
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

final class PromptTextView: NSTextView {
    var onSubmit: (() -> Void)?
    var onCancel: (() -> Void)?
    var onFocusChange: ((Bool) -> Void)?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // Every text view in the window gets this call, those of hidden tabs too.
        if window?.firstResponder === self,
           event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           event.keyCode == 36 || event.keyCode == 76 {
            onSubmit?(); return true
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

    /// Paste plain text only.
    override func paste(_ sender: Any?) { pasteAsPlainText(sender) }
}
