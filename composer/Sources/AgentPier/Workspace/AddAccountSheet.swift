import SwiftUI

/// Figma's frame 08b: a new Claude or Codex account with a folder of its own.
/// Copilot is not offered: AgentPier runs its CLI's one sign-in only.
struct AddAccountSheet: View {
    /// The account is saved; its sign-in comes next.
    let onAdded: (AgentID) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var provider = ProviderKind.claude
    @State private var name = ""
    @State private var descriptor = ""
    @State private var failure: String?

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var binary: String { provider == .claude ? "claude" : "codex" }
    private var installed: Bool { ExecutableLocator.find(binary) != nil }
    private var taken: Bool {
        AgentID.accountRows.contains { $0.label.caseInsensitiveCompare(trimmed) == .orderedSame }
    }

    private var problem: String? {
        if !installed { return "\(provider.name) is not installed: the command \(binary) was not found." }
        if taken { return "Another account already has this name." }
        return failure
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                Text("Add an account").font(Theme.font(16, .semibold)).foregroundStyle(Theme.Palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                note("It gets its own folder, so it stays separate from your other accounts.")
            }
            field("Provider") {
                HStack(spacing: Theme.Space.xs) {
                    choice(.claude)
                    choice(.codex)
                }
            }
            field("Name") { input("Name", text: $name) }
            field("Description", hint: "Optional") { input("Description", text: $descriptor) }
            field("Folder") {
                Text(AccountRegistry.proposal(provider, name: trimmed).home)
                    .font(Theme.Typeface.path)
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .textSelection(.enabled)
                    .modifier(Box())
            }
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .font(Theme.Typeface.secondary)
                    .foregroundStyle(Theme.Palette.warning)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Label("Next, \(provider.name) opens its own sign-in. AgentPier never sees your password.", systemImage: "lock")
                    .font(Theme.Typeface.secondary)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: Theme.Space.xs) {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(AccountButtonStyle(agent: .fallback, secondary: true))
                    .keyboardShortcut(.cancelAction)
                Button("Add and Sign In", action: add)
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.Palette.focus)
                    .keyboardShortcut(.defaultAction)
                    .disabled(trimmed.isEmpty || taken || !installed)
            }
        }
        .padding(Theme.Space.lg)
        .frame(width: 420.zoomed)
        .background(Theme.Palette.popoverBackground)
    }

    private func add() {
        do {
            let agent = try AccountRegistry.add(provider, name: trimmed,
                                                descriptor: descriptor.trimmingCharacters(in: .whitespacesAndNewlines))
            dismiss()
            onAdded(agent)
        } catch {
            failure = error.localizedDescription
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(Theme.Typeface.secondary).foregroundStyle(Theme.Palette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func field(_ title: String, hint: String = "", @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6.zoomed) {
            HStack {
                Text(title).font(Theme.Typeface.secondary.weight(.medium)).foregroundStyle(Theme.Palette.textPrimary)
                Spacer()
                Text(hint).font(Theme.Typeface.caption).foregroundStyle(Theme.Palette.textMuted)
            }
            content()
        }
    }

    private func input(_ label: String, text: Binding<String>) -> some View {
        TextField("", text: text)
            .textFieldStyle(.plain)
            .font(Theme.Typeface.control)
            .foregroundStyle(Theme.Palette.textPrimary)
            .accessibilityLabel(label)
            .modifier(Box())
    }

    private func choice(_ kind: ProviderKind) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control)
        let selected = provider == kind
        return Button {
            provider = kind
            failure = nil
        } label: {
            HStack(spacing: Theme.Space.xs) {
                BrandGlyph(mark: kind.mark, color: kind == .claude ? Theme.Palette.textPrimary : Theme.Palette.textSecondary, size: 16.zoomed)
                Text(kind.name).font(Theme.font(13, .medium)).foregroundStyle(Theme.Palette.textPrimary)
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark.circle").foregroundStyle(Theme.Palette.focus).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, Theme.Space.sm)
            .frame(height: 40.zoomed)
            .background(selected ? Theme.Palette.selection : .clear, in: shape)
            .overlay(shape.strokeBorder(selected ? Theme.Palette.focus : Theme.Palette.borderStrong))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private struct Box: ViewModifier {
        func body(content: Content) -> some View {
            let shape = RoundedRectangle(cornerRadius: Theme.Radius.control)
            content
                .padding(.horizontal, 10.zoomed)
                .frame(maxWidth: .infinity, minHeight: 30.zoomed, alignment: .leading)
                .background(Theme.Palette.windowBackground, in: shape)
                .overlay(shape.strokeBorder(Theme.Palette.borderStrong))
        }
    }
}
