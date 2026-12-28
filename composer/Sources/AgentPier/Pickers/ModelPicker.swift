import SwiftUI

struct ModelPicker: View {
    @Bindable var model: ComposerModel
    @State private var highlighted = 0
    @FocusState private var focused: Bool

    @State private var showsOlder = false

    /// nil entry = "Default" (no override). Older versions come last.
    private var entries: [ModelOption?] {
        let models = model.catalog?.models ?? []
        let older = showsOlder ? models.filter { $0.isOlder == true } : []
        return [nil] + (models.filter { $0.isOlder != true } + older).map { Optional($0) }
    }
    private var selectedID: String? { model.selectedModel?.id ?? model.model }
    private var hasOlder: Bool { model.catalog?.models.contains { $0.isOlder == true } == true }
    /// The "Older versions" row follows the models while they are hidden.
    private var rowCount: Int { entries.count + (hasOlder && !showsOlder ? 1 : 0) }

    var body: some View {
        ScrollViewReader { proxy in
            list.onChange(of: highlighted) { proxy.scrollTo(highlighted) }
                // A new list may have another order: the highlight stays on its model.
                .onChange(of: entries.map { $0?.id }) { old, new in
                    guard old.indices.contains(highlighted), let id = old[highlighted] else { return }
                    highlighted = new.firstIndex(of: model.catalog?.model(id)?.id ?? id) ?? 0
                }
        }
    }

    private var list: some View {
        PopoverSurface(width: 320, border: Theme.isTerminal ? model.agent.accent : Theme.Palette.border) {
            HStack {
                SectionLabel(text: "Model")
                Spacer()
                refreshButton.padding(.trailing, 4.zoomed).padding(.top, 4.zoomed)
            }
            ForEach(Array(entries.enumerated()), id: \.offset) { index, option in
                row(option, index: index).id(index)
            }
            if rowCount > entries.count { olderRow.id(entries.count) }
            if let missing = unavailableSelection {
                PickerRowView(title: missing, subtitle: "Not in the current model list",
                              isSelected: true, isEnabled: false) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(Theme.font(11))
                        .foregroundStyle(Theme.Palette.warning)
                }
            }
            Divider1()
            statusFooter
        }
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .listKeyboardNavigation(count: rowCount, highlighted: $highlighted,
                                onSelect: { $0 < entries.count ? choose(entries[$0]) : showOlder() },
                                onDigit: { digit in
                                    // 1 = Default, 2… = models, as in Claude Desktop.
                                    if digit <= entries.count { choose(entries[digit - 1]) }
                                },
                                onClose: { model.popover = nil })
        .onAppear {
            showsOlder = model.selectedModel?.isOlder == true
            highlighted = entries.firstIndex { $0?.id == selectedID } ?? 0
            focused = true
        }
    }

    private func row(_ option: ModelOption?, index: Int) -> some View {
        let title = option?.displayName ?? "Default"
        let subtitle: String = {
            guard let option else { return model.defaultModelDescription }
            return option.detail
        }()
        return PickerRowView(title: title, subtitle: subtitle,
                             tag: option?.isProviderDefault == true ? "Recommended" : nil,
                             tagColor: Theme.Palette.success.opacity(0.85),
                             isSelected: option?.id == selectedID,
                             isHighlighted: index == highlighted) {
            if index < 9 {
                Text("\(index + 1)")
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
        .onHover { if $0 { highlighted = index } }
        .onTapGesture { choose(option) }
        .accessibilityAction { choose(option) }
    }

    private var olderRow: some View {
        PickerRowView(title: "Older versions", isHighlighted: highlighted == entries.count) {
            Image(systemName: "chevron.down")
                .font(Theme.font(10))
                .foregroundStyle(Theme.Palette.textMuted)
        }
        .onHover { if $0 { highlighted = entries.count } }
        .onTapGesture { showOlder() }
        .accessibilityAction { showOlder() }
    }

    /// The first older model takes the place of the row, so the highlight stays.
    private func showOlder() { showsOlder = true }

    private var unavailableSelection: String? {
        guard let id = model.model, model.catalog?.model(id) == nil else { return nil }
        return id
    }

    private var refreshButton: some View {
        Button {
            model.refreshCatalog(model.agent)
        } label: {
            if model.status == .refreshing || model.status == .loading {
                ProgressView().controlSize(.mini).zoomedControl()
            } else {
                Image(systemName: "arrow.clockwise")
            }
        }
        .buttonStyle(IconButtonStyle())
        .help("Refresh model list")
        .accessibilityLabel("Refresh model list")
    }

    @ViewBuilder private var statusFooter: some View {
        let (icon, color, text) = statusText
        HStack(alignment: .top, spacing: 6.zoomed) {
            Image(systemName: icon).font(Theme.font(10)).foregroundStyle(color).padding(.top, 1.zoomed)
            Text(text)
                .font(Theme.Typeface.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10.zoomed)
        .padding(.vertical, 6.zoomed)
    }

    private var statusText: (String, Color, String) {
        let catalog = model.catalog
        let age = catalog.map { RelativeTime.string($0.fetchedAt) } ?? ""
        let version = catalog?.agentVersion.map { " \($0)" } ?? ""
        if model.agent.isPreview { return ("info.circle", Theme.Palette.textMuted, CopilotProvider.notConnected) }
        switch model.status {
        case .failed(let reason):
            if catalog?.source == .documented {
                return ("exclamationmark.triangle", Theme.Palette.warning,
                        "Couldn't get the model list, so each name runs the latest version. \(reason)")
            }
            if catalog != nil {
                return ("exclamationmark.triangle", Theme.Palette.warning,
                        "Couldn't refresh — list from \(age) may be outdated. \(reason)")
            }
            return ("exclamationmark.triangle", Theme.Palette.warning,
                    "Model discovery failed: \(reason) Default stays available.")
        case .loading:
            return ("clock", Theme.Palette.textMuted, "Discovering models…")
        case .refreshing, .ready:
            guard let catalog else { return ("clock", Theme.Palette.textMuted, "Discovering models…") }
            switch catalog.source {
            case .live:
                return ("checkmark.circle", Theme.Palette.success, "Live from \(model.agent.provider == .claude ? "Claude Code" : "Codex")\(version) · \(age)")
            case .cached:
                return ("clock", Theme.Palette.textMuted, "Cached list from \(age) · refreshing")
            case .documented:
                return ("info.circle", Theme.Palette.textMuted,
                        "Each name runs the latest version. Getting the current list…")
            }
        }
    }

    private func choose(_ option: ModelOption?) {
        model.selectModel(option?.id)
        model.popover = nil
    }
}
