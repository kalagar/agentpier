import AppKit
import Observation
import SwiftUI

/// State of the right side panel. Shells live here rather than in the views, so
/// they keep running while the panel is closed or another project is selected.
@MainActor
@Observable
final class SidePanel {
    var shown = false { didSet { takesFocus = shown } }
    /// Set by showing the panel or opening a shell, used once. Switching project
    /// must not move typing from the tab into a shell.
    @ObservationIgnored var takesFocus = false
    /// One login shell per project folder.
    private var shells: [String: TerminalProcess] = [:]

    func shell(for project: Project) -> TerminalProcess? {
        shells[project.path].flatMap { $0.ended ? nil : $0 }
    }

    func openShell(in project: Project) {
        guard shell(for: project) == nil else { return }
        shells[project.path] = TerminalProcess.shell(in: project, fontSize: 12)
        takesFocus = true
    }

    func closeShell(in project: Project) { shells.removeValue(forKey: project.path)?.stop() }
    func stopAll() { shells.values.forEach { $0.stop() } }
}

/// The panel's content: a terminal in the selected project's folder.
struct SidePanelView: View {
    let panel: SidePanel
    let project: Project?
    let missing: Bool
    /// Called before a shell opens, to check the folder again.
    let onCheckFolder: () -> Void

    private static let iTerm = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.googlecode.iterm2")

    var body: some View {
        if let project {
            VStack(spacing: 0) {
                header(project)
                if let shell = panel.shell(for: project) {
                    ShellHost(shell: shell) {
                        defer { panel.takesFocus = false }
                        return panel.takesFocus
                    }
                        .id(ObjectIdentifier(shell))
                        .padding(Theme.Space.xxs)
                } else {
                    ShellPlaceholder(project: project, missing: missing) {
                        onCheckFolder()
                        panel.openShell(in: project)
                    }
                }
            }
            .onChange(of: project.path) { panel.takesFocus = false }
        } else {
            EmptyState(title: "No project", icon: "folder", text: "Select a project to open a terminal.") { EmptyView() }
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
                let button = Button("Open in iTerm2", systemImage: "arrow.up.forward.app") {
                    NSWorkspace.shared.open([project.url], withApplicationAt: iTerm,
                                            configuration: NSWorkspace.OpenConfiguration())
                }
                // Only the icon where the name would leave no room for the folder.
                Group {
                    if Zoom.shared.percent > 130 { button.labelStyle(.iconOnly) } else { button.fixedSize() }
                }
                .buttonStyle(.borderless)
                .help("Open this folder in iTerm2")
            }
            Button("Hide Terminal Panel", systemImage: "sidebar.right") { panel.shown = false }
                .labelStyle(.iconOnly)
                .buttonStyle(IconButtonStyle(tint: Theme.Palette.textSecondary))
                .help("Hide the terminal panel (⌘J)")
        }
        .foregroundStyle(Theme.Palette.textSecondary)
        .padding(.leading, 14.zoomed)
        .padding(.trailing, Theme.Space.sm)
        .modifier(WindowHeader())
    }
}
