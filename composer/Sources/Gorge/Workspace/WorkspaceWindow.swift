import AppKit
import Observation

/// Keeps the window's buttons level with the tabs, whose height follows the zoom.
final class WorkspaceWindow: NSWindow {
    // The system puts the buttons back in both.
    override func setFrame(_ frame: NSRect, display: Bool) {
        super.setFrame(frame, display: display)
        levelButtons()
    }

    override func layoutIfNeeded() {
        super.layoutIfNeeded()
        levelButtons()
    }

    func keepButtonsLevel() {
        withObservationTracking { levelButtons() } onChange: { [weak self] in
            Task { @MainActor in self?.keepButtonsLevel() }
        }
    }

    private func levelButtons() {
        let height = WindowHeader.height
        // In full screen, the buttons are in a bar of their own.
        guard !styleMask.contains(.fullScreen),
              let bar = standardWindowButton(.closeButton)?.superview, let container = bar.superview, let frameView = container.superview else { return }
        // The buttons only take clicks inside the bar.
        let area = NSRect(x: 0, y: frameView.isFlipped ? 0 : frameView.bounds.height - height, width: frameView.bounds.width, height: height)
        if container.frame != area { container.frame = area }
        if bar.frame != container.bounds { bar.frame = container.bounds }
        for type in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            guard let button = standardWindowButton(type) else { continue }
            let y = ((height - button.frame.height) / 2).rounded()
            if button.frame.minY != y { button.setFrameOrigin(NSPoint(x: button.frame.minX, y: y)) }
        }
    }
}
