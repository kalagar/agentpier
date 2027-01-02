import SwiftUI

/// Under the message box: the mode the chat uses. Opens `PermissionPicker`.
struct PermissionButton: View {
    let mode: PermissionMode
    let isOpen: Bool
    let action: () -> Void
    @State private var hovering = false

    private var color: Color {
        if mode.isDangerous { return Theme.Palette.error }
        return isOpen || hovering ? Theme.Palette.textPrimary : Theme.Palette.textSecondary
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6.zoomed) {
                if !Theme.isTerminal || mode.isDangerous { Image(systemName: mode.symbol).font(Theme.font(12)) }
                Text(Theme.isTerminal ? mode.title.lowercased() : mode.title).lineLimit(1)
                if Theme.isTerminal { Text("▾") } else { Image(systemName: "chevron.down").font(Theme.font(9, .semibold)) }
            }
            .font(Theme.Typeface.secondary)
            .foregroundStyle(color)
            .padding(.horizontal, (Theme.isTerminal ? 4 : 10).zoomed)
            .frame(height: (Theme.isTerminal ? 24 : 28).zoomed)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                .fill(isOpen || hovering ? Theme.Palette.hover : Theme.isTerminal ? Theme.Palette.elevated : .clear))
            .terminalBorder()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Permissions: \(mode.detail.isEmpty ? mode.title : mode.detail)")
        .accessibilityLabel("Permissions: \(mode.title)")
        .popoverAnchor(.permission)
    }
}

struct PermissionPicker: View {
    let account: AgentID
    let directory: String
    let current: PermissionMode
    let onSelect: (PermissionMode) -> Void
    let onClose: () -> Void
    @State private var highlighted = 0
    @State private var setting: PermissionMode?
    @FocusState private var focused: Bool

    private var modes: [PermissionMode] { PermissionMode.offered(for: account.provider) }
    static func width(for account: AgentID) -> CGFloat { account.provider == .codex ? 400 : 440 }

    var body: some View {
        PopoverSurface(width: Self.width(for: account)) {
            HStack(spacing: 0) {
                SectionLabel(text: "Permissions")
                Text(account.label)
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .lineLimit(1)
                    .padding(.trailing, 10.zoomed)
            }
            ForEach(Array(modes.enumerated()), id: \.offset) { index, mode in
                if mode.isDangerous { Divider1() }
                row(mode, index: index)
            }
        }
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .listKeyboardNavigation(count: modes.count, highlighted: $highlighted,
                                onSelect: { choose(modes[$0]) },
                                onDigit: { if $0 <= modes.count { choose(modes[$0 - 1]) } },
                                onClose: onClose)
        .onAppear {
            highlighted = modes.firstIndex(of: current) ?? 0
            setting = PermissionMode.accountSetting(for: account, in: directory)
            focused = true
        }
    }

    private func row(_ mode: PermissionMode, index: Int) -> some View {
        let color = mode.isDangerous ? Theme.Palette.error : nil
        return PickerRowView(title: mode.title, titleColor: color, subtitle: mode.detail,
                             tag: mode == setting ? "Account setting" : nil,
                             isSelected: mode == current, isHighlighted: index == highlighted) {
            Image(systemName: mode.symbol)
                .font(Theme.font(13))
                .foregroundStyle(color ?? Theme.Palette.textSecondary)
                .frame(width: 20.zoomed)
                .accessibilityHidden(true)
        } trailing: {
            EmptyView()
        }
        .onHover { if $0 { highlighted = index } }
        .onTapGesture { choose(mode) }
        .accessibilityAction { choose(mode) }
    }

    private func choose(_ mode: PermissionMode) {
        onSelect(mode)
        onClose()
    }
}
