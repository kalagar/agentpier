import AppKit
import Observation
import SwiftTerm
import SwiftUI

/// One embedded PTY: a side panel shell, a terminal tab or a sign-in. It lives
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
        followZoom()
        view.startProcess(executable: executable, args: args, currentDirectory: directory)
    }

    private func useThemeColours() {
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
            let size = fontSize.zoomed
            view.font = NSFont(name: "JetBrainsMono-Regular", size: size) ?? .monospacedSystemFont(ofSize: size, weight: .regular)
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
    var wantsFocus: () -> Bool = { true }

    /// Skips the empty size a new view starts with, which would reflow the
    /// terminal's text to a few columns on every tab switch.
    private final class Container: NSView {
        override func setFrameSize(_ size: NSSize) {
            super.setFrameSize(size)
            if size.width > 0, size.height > 0 { subviews.first?.frame = bounds }
        }
    }

    func makeNSView(context: Context) -> NSView {
        let container = Container()
        let view = shell.view
        container.addSubview(view)
        DispatchQueue.main.async { if wantsFocus() { view.window?.makeFirstResponder(view) } }
        return container
    }

    func updateNSView(_ view: NSView, context: Context) {}
}

/// Shown where no shell runs: opens one, or says that the folder is missing.
struct ShellPlaceholder: View {
    let project: Project
    let missing: Bool
    let onOpen: () -> Void

    var body: some View {
        EmptyState(title: "Terminal", icon: "terminal", text: missing ? project.missingText : project.abbreviatedPath) {
            PushButton(title: "Open Terminal", action: onOpen).buttonStyle(.borderedProminent)
        }
        .frame(maxHeight: .infinity) // keeps what is above it at the top
    }
}
