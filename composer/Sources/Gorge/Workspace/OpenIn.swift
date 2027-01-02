import AppKit
import SwiftUI

/// The apps that the header's ⋮ menu opens a project folder in.
enum OpenTarget: String, CaseIterable {
    case vsCode = "com.microsoft.VSCode"
    case finder = "com.apple.finder"

    var title: String {
        let title = self == .vsCode ? "Open in VS Code" : "Open in Finder"
        return Theme.isTerminal ? title.lowercased() : title
    }

    /// Those installed, with where each one is.
    static func installed(
        _ find: (String) -> URL? = { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }
    ) -> [(target: OpenTarget, app: URL)] {
        allCases.compactMap { target in find(target.rawValue).map { (target, $0) } }
    }

    static func open(_ folder: URL, in app: URL) {
        NSWorkspace.shared.open([folder], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            if let error { DispatchQueue.main.async { _ = NSApp.presentError(error) } }
        }
    }
}

/// Figma's "Open In Menu".
struct OpenInMenu: View {
    let folder: URL
    let onClose: () -> Void
    // Read each time the menu opens, so an app installed since is there.
    @State private var rows = OpenTarget.installed()
    @State private var highlighted = 0
    @FocusState private var focused: Bool

    var body: some View {
        PopoverSurface(width: 200, border: Theme.Palette.border) {
            ForEach(Array(rows.enumerated()), id: \.element.target) { index, row in
                Button { open(row.app) } label: {
                    HStack(spacing: Theme.Space.xs) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: row.app.path))
                            .resizable()
                            .frame(width: 16.zoomed, height: 16.zoomed)
                            .accessibilityHidden(true)
                        Text(row.target.title).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .font(Theme.isTerminal ? Theme.Typeface.secondary : Theme.Typeface.control)
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .padding(.horizontal, Theme.Space.xs)
                    .frame(height: 30.zoomed)
                    .background(index == highlighted ? Theme.Palette.hover : .clear,
                                in: RoundedRectangle(cornerRadius: Theme.Radius.row))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { if $0 { highlighted = index } }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .listKeyboardNavigation(
            count: rows.count, highlighted: $highlighted,
            onSelect: { if rows.indices.contains($0) { open(rows[$0].app) } }, onClose: onClose
        )
        .onAppear { focused = true }
        // For example a click in the chat.
        .onChange(of: focused) { if !focused { onClose() } }
    }

    private func open(_ app: URL) {
        onClose()
        OpenTarget.open(folder, in: app)
    }
}
