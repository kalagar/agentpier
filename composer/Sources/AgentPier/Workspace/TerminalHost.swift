import SwiftTerm
import SwiftUI

/// One embedded PTY running a staged launch script (`zsh -l <script>`).
/// `-l` loads the login profile so Homebrew/npm paths are found when the app
/// was started from Finder.
struct TerminalHost: NSViewRepresentable {
    let session: Session

    func makeCoordinator() -> Coordinator { Coordinator(session: session) }

    func makeNSView(context: Context) -> LocalProcessTerminalView {
        let view = LocalProcessTerminalView(frame: .zero)
        view.processDelegate = context.coordinator
        view.font = NSFont(name: "JetBrainsMono-Regular", size: 13)
            ?? .monospacedSystemFont(ofSize: 13, weight: .regular)
        view.startProcess(executable: "/bin/zsh", args: ["-l", session.scriptPath ?? ""],
                          currentDirectory: session.project?.path ?? NSHomeDirectory())
        return view
    }

    func updateNSView(_ view: LocalProcessTerminalView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, LocalProcessTerminalViewDelegate {
        let session: Session
        init(session: Session) { self.session = session }

        func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}
        func setTerminalTitle(source: LocalProcessTerminalView, title: String) {}
        func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
        func processTerminated(source: TerminalView, exitCode: Int32?) {
            Task { @MainActor in self.session.terminalEnded = true }
        }
    }
}
