import AppKit
import Observation
import SwiftTerm
import SwiftUI

/// State of the right side panel. Shells live here rather than in the views, so
/// they keep running while the panel is closed or another session is selected.
@MainActor
@Observable
final class SidePanel: NSObject, LocalProcessTerminalViewDelegate {
    var shown = false
    /// One login shell per project folder.
    private var shells: [String: LocalProcessTerminalView] = [:]

    func shell(for directory: String) -> LocalProcessTerminalView? { shells[directory] }

    func openShell(in directory: String) {
        guard shells[directory] == nil else { return }
        let view = LocalProcessTerminalView(frame: .zero)
        view.processDelegate = self
        view.font = NSFont(name: "JetBrainsMono-Regular", size: 12)
            ?? .monospacedSystemFont(ofSize: 12, weight: .regular)
        view.startProcess(executable: ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh",
                          args: ["-l"], currentDirectory: directory)
        shells[directory] = view
    }

    func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}
    func setTerminalTitle(source: LocalProcessTerminalView, title: String) {}
    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
    func processTerminated(source: TerminalView, exitCode: Int32?) {
        Task { @MainActor in
            for (directory, view) in self.shells where view === source { self.shells[directory] = nil }
        }
    }
}

/// The panel's content: a terminal in the selected session's project folder.
struct SidePanelView: View {
    let panel: SidePanel
    let project: Project?

    private static let iTerm = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.googlecode.iterm2")

    var body: some View {
        if let project {
            VStack(spacing: 0) {
                header(project)
                Divider()
                if let shell = panel.shell(for: project.path) {
                    ShellHost(shell: shell)
                        .id(ObjectIdentifier(shell))
                        .padding(Theme.Space.xxs)
                } else {
                    ContentUnavailableView {
                        Label("Terminal", systemImage: "terminal")
                    } description: {
                        Text(project.abbreviatedPath)
                    } actions: {
                        Button("Open Terminal") { panel.openShell(in: project.path) }
                            .buttonStyle(.borderedProminent)
                    }
                    .frame(maxHeight: .infinity) // keeps the header at the top
                }
            }
        } else {
            ContentUnavailableView("No project", systemImage: "folder",
                                   description: Text("Select a project to open a terminal."))
        }
    }

    private func header(_ project: Project) -> some View {
        HStack(spacing: Theme.Space.xs) {
            Image(systemName: "terminal")
            Text(project.abbreviatedPath)
                .font(Theme.Typeface.path)
                .lineLimit(1)
                .truncationMode(.head)
            Spacer()
            if let iTerm = Self.iTerm {
                Button("Open in iTerm2", systemImage: "arrow.up.forward.app") {
                    NSWorkspace.shared.open([project.url], withApplicationAt: iTerm,
                                            configuration: NSWorkspace.OpenConfiguration())
                }
                .buttonStyle(.borderless)
                .help("Open this folder in iTerm2")
            }
        }
        .foregroundStyle(Theme.Palette.textSecondary)
        .padding(.horizontal, Theme.Space.sm)
        .padding(.vertical, Theme.Space.xs)
    }
}

/// Places an existing terminal view in the panel and gives it keyboard focus.
private struct ShellHost: NSViewRepresentable {
    let shell: LocalProcessTerminalView

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        shell.frame = container.bounds
        shell.autoresizingMask = [.width, .height]
        container.addSubview(shell)
        DispatchQueue.main.async { [shell] in shell.window?.makeFirstResponder(shell) }
        return container
    }

    func updateNSView(_ view: NSView, context: Context) {}
}
