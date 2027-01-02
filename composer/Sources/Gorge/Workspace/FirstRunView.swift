import SwiftUI

/// Figma's "07 First Run": the workspace while there is no project.
struct FirstRunView: View {
    let auth: AuthModel
    let onAddProject: () -> Void
    let onSignIn: (AgentID) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Add your first project")
                    .font(Theme.font(26, .semibold))
                    .tracking(-0.52.zoomed)
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("Choose a folder to work in it with Claude, Codex or a terminal.")
                    .font(Theme.Typeface.body)
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .padding(.top, 10.zoomed)
                HStack(spacing: 14.zoomed) {
                    addButton
                    Text("or drop a folder anywhere in this window")
                        .font(Theme.Typeface.control)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
                .padding(.top, Theme.Space.lg)
                Hairline(.horizontal).padding(.top, Theme.Space.xl)
                accounts.padding(.top, Theme.Space.lg)
            }
            .frame(maxWidth: 440.zoomed, alignment: .leading)
            .padding(Theme.Space.xl)
            .frame(maxWidth: .infinity)
            .containerRelativeFrame(.vertical) { height, _ in height }
        }
        .scrollBounceBehavior(.basedOnSize)
        .onAppear { auth.checkSignIns() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            auth.checkSignIns()
        }
        .alert(auth.failure?.title ?? "", isPresented: Binding(get: { auth.failure != nil },
                                                               set: { if !$0 { auth.failure = nil } })) {
            Button("OK") {}
        } message: {
            Text(auth.failure?.reason ?? "")
        }
    }

    private var addButton: some View {
        Button(action: onAddProject) {
            HStack(spacing: 6.zoomed) {
                Text("Add Project").font(Theme.Typeface.secondary.weight(.medium))
                Text("⌘O").font(Theme.Typeface.caption).foregroundStyle(Theme.Palette.faded(Theme.Palette.onAccent, 0.75)).accessibilityHidden(true)
            }
            .foregroundStyle(Theme.Palette.onAccent)
            .padding(.horizontal, Theme.Space.sm)
            .frame(height: 32.zoomed)
            .background(Theme.Palette.focus, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var accounts: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            HStack {
                Text("Accounts")
                    .font(Theme.Typeface.secondary.weight(.medium))
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("Found on this Mac")
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
            .padding(.bottom, Theme.Space.xs)
            ForEach(AgentID.accountRows) { row($0) }
        }
    }

    private func row(_ agent: AgentID) -> some View {
        HStack(spacing: 10.zoomed) {
            BrandGlyph(mark: agent.mark, color: agent.accent, size: 15)
            Text(agent.label)
                .font(Theme.Typeface.controlMedium)
                .foregroundStyle(Theme.Palette.textPrimary)
                .lineLimit(1)
            Spacer()
            if let status = auth.statuses[agent] {
                if status.loggedIn {
                    Label("Signed in", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Theme.Palette.success)
                } else {
                    Text("Signed out").foregroundStyle(Theme.Palette.textMuted).help(status.detail)
                    Button("Sign In") { onSignIn(agent) }
                        .buttonStyle(.plain)
                        .font(Theme.Typeface.secondary.weight(.medium))
                        .foregroundStyle(Theme.Palette.focus)
                        .padding(.leading, 6.zoomed)
                        .accessibilityLabel("Sign In to \(agent.label)")
                }
            } else {
                ProgressView().controlSize(.small).zoomedControl()
            }
        }
        .font(Theme.Typeface.secondary)
        .frame(height: 36.zoomed)
    }
}

/// While there is no project, a folder dropped on the window becomes one. Not
/// later: a chat takes dropped files itself.
struct FirstFolderDrop: ViewModifier {
    let store: SessionStore

    func body(content: Content) -> some View {
        if !store.projects.isEmpty { content } else {
            content.dropDestination(for: URL.self) { urls, _ in
                let folders = urls.filter {
                    let values = try? $0.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
                    return values?.isDirectory == true && values?.isPackage != true
                }
                for url in folders {
                    store.open(Project(path: Project.normalizedPath(url), lastOpened: nil, isFavorite: false))
                }
                return !folders.isEmpty
            }
        }
    }
}
