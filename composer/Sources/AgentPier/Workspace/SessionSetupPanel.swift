import SwiftUI

/// Second column of a session: which agent, project, model and effort it uses.
/// Editable until the first message starts the agent.
struct SessionSetupPanel: View {
    @Bindable var setup: ComposerModel
    let locked: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            field("Agent") {
                Picker("Agent", selection: Binding(get: { setup.agent }, set: { setup.selectAgent($0) })) {
                    ForEach(AgentID.allCases, id: \.self) { Text($0.label).tag($0) }
                }
            }
            field("Project") {
                Menu {
                    ForEach(setup.recentProjects) { project in
                        Button(project.name) { setup.selectProject(project) }
                    }
                    Divider()
                    Button("Browse…") { setup.browse() }
                } label: {
                    Text(setup.project?.name ?? "Select folder").lineLimit(1).truncationMode(.middle)
                }
            }
            field("Model") {
                Picker("Model", selection: Binding(get: { setup.model }, set: { setup.selectModel($0) })) {
                    Text("Default").tag(String?.none)
                    ForEach(setup.catalog?.models ?? []) { Text($0.displayName).tag(Optional($0.id)) }
                }
            }
            field("Effort") {
                Picker("Effort", selection: Binding(get: { setup.effort }, set: { setup.selectEffort($0) })) {
                    Text("Default").tag(String?.none)
                    ForEach(setup.availableEfforts) { Text($0.label).tag(Optional($0.id)) }
                }
            }
            if locked {
                note("Fixed for this running session.", "lock")
            } else if let issue = setup.blockingIssue {
                note(issue, "exclamationmark.triangle")
            } else {
                note("Starts with your first message.", "paperplane")
            }
            Spacer()
        }
        .labelsHidden()
        .disabled(locked)
        .padding(Theme.Space.md)
        .frame(width: 240)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.Palette.composerBackground)
    }

    private func field<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.Typeface.sectionLabel).foregroundStyle(Theme.Palette.textMuted)
            content().frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func note(_ text: String, _ icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(Theme.Typeface.caption)
            .foregroundStyle(Theme.Palette.textSecondary)
    }
}
