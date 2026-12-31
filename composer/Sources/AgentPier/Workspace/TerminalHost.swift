import AppKit
import Observation
import SwiftTerm
import SwiftUI

/// One embedded PTY: a terminal in the side panel or a sign-in. It lives
/// outside the SwiftUI views, so it keeps running while it is not shown.
@MainActor
@Observable
final class TerminalProcess: NSObject, LocalProcessTerminalViewDelegate {
    @ObservationIgnored let view = LocalProcessTerminalView(frame: .zero)
    private(set) var ended = false
    @ObservationIgnored var onExit: ((Int32?) -> Void)?
    /// At 100%.
    @ObservationIgnored private let fontSize: CGFloat

    init(executable: String, args: [String], directory: String, fontSize: CGFloat = 13) {
        self.fontSize = fontSize
        super.init()
        view.processDelegate = self
        useThemeColours()
        NotificationCenter.default.addObserver(self, selector: #selector(lookChanged), name: Theme.lookDidChange, object: nil)
        followZoom()
        view.startProcess(executable: executable, args: args, currentDirectory: directory)
    }

    @objc private func lookChanged() { useThemeColours() }

    /// The terminal keeps copies, so they are read in the look that is on.
    private func useThemeColours() {
        NSApp.effectiveAppearance.performAsCurrentDrawingAppearance { copyThemeColours() }
        view.needsDisplay = true
    }

    private func copyThemeColours() {
        typealias Palette = Theme.Palette
        view.nativeBackgroundColor = NSColor(Palette.windowBackground)
        view.nativeForegroundColor = NSColor(Palette.textPrimary)
        view.caretColor = NSColor(Palette.textPrimary)
        // Black, red, green, yellow, blue, magenta, cyan and white, then the bright ones.
        let normal = [Palette.borderStrong, Palette.error, Palette.success, Palette.warning,
                      Palette.focus, Palette.codeKeyword, Palette.accountBlue, Palette.textSecondary]
        let bright = [Palette.textMuted] + normal[1...6] + [Palette.textPrimary]
        view.installColors((normal + bright).map {
            let colour = NSColor($0).usingColorSpace(.sRGB)!
            func part(_ value: CGFloat) -> UInt16 { UInt16((value * 65535).rounded()) }
            return SwiftTerm.Color(red: part(colour.redComponent), green: part(colour.greenComponent), blue: part(colour.blueComponent))
        })
    }

    /// Also while hidden. The program only learns its new number of rows and columns.
    private func followZoom() {
        withObservationTracking {
            view.font = Theme.Typeface.code(fontSize)
        } onChange: { [weak self] in
            Task { @MainActor in self?.followZoom() }
        }
    }

    /// The user's login shell in the project folder; nil when the folder is missing.
    static func shell(in project: Project, fontSize: CGFloat = 13) -> TerminalProcess? {
        guard project.exists else { return nil }
        return TerminalProcess(executable: ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh",
                               args: ["-l"], directory: project.path, fontSize: fontSize)
    }

    /// The commands that end with the shell, the one in front first. Each is a
    /// job, a process group of its own; an idle shell has none.
    var jobs: [ShellJob] { view.process.shellPid > 0 && !ended ? ShellJob.all(of: view.process.shellPid) : [] }

    /// Hangs up, like closing a terminal window: interactive zsh ignores SIGTERM.
    func stop() {
        let pid = view.process.shellPid
        if pid > 0 { kill(pid, SIGHUP) } // 0 would signal AgentPier itself.
    }

    func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}
    func setTerminalTitle(source: LocalProcessTerminalView, title: String) {}
    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
    func processTerminated(source: TerminalView, exitCode: Int32?) {
        ended = true
        onExit?(exitCode)
    }
}

/// Places an existing terminal view and gives it keyboard focus if wanted.
struct ShellHost: NSViewRepresentable {
    let shell: TerminalProcess
    let wantsFocus: () -> Bool

    /// Skips the empty size a new view starts with, which would reflow the
    /// terminal's text to a few columns on every tab switch.
    private final class Container: NSView {
        var wantsFocus: () -> Bool = { false }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil else { return }
            // One step later than a new chat's message box, which takes the focus too.
            DispatchQueue.main.async {
                DispatchQueue.main.async { [self] in
                    if let window, wantsFocus() { window.makeFirstResponder(subviews.first) }
                }
            }
        }

        override func setFrameSize(_ size: NSSize) {
            super.setFrameSize(size)
            if size.width > 0, size.height > 0 { subviews.first?.frame = bounds }
        }
    }

    func makeNSView(context: Context) -> NSView {
        let container = Container()
        container.wantsFocus = wantsFocus
        container.addSubview(shell.view)
        return container
    }

    func updateNSView(_ view: NSView, context: Context) {}
}
