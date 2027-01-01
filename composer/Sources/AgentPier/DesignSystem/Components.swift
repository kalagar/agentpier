import SwiftUI

/// Control in the message box: filled, a little brighter on hover/press.
struct ChipButtonStyle: ButtonStyle {
    var isActive = false
    /// Tints the control with the account's colour.
    var accent: Color?
    @State private var hovering = false

    private var fill: Color {
        if let accent { return accent.opacity(isActive || hovering ? Theme.Tint.effortActive : Theme.Tint.effort) }
        return isActive ? Theme.Palette.selection : (hovering ? Theme.Palette.hover : Theme.Palette.popoverBackground)
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.isTerminal ? Theme.Typeface.secondary : Theme.Typeface.bodyMedium)
            // On the stronger tint, the accent would be hard to read.
            .foregroundStyle(isActive || hovering || Theme.isTerminal ? Theme.Palette.textPrimary : accent ?? Theme.Palette.textPrimary)
            .padding(.horizontal, (Theme.isTerminal ? 4 : 13).zoomed)
            .frame(height: (Theme.isTerminal ? 24 : 34).zoomed)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                    .fill(fill)
            )
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
            .terminalBorder()
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .onHover { hovering = $0 }
            .motion(Theme.Motion.quick, value: hovering)
            .motion(Theme.Motion.quick, value: configuration.isPressed)
    }
}

extension View {
    /// On a light row: icons and hints keep their colours on a dark patch, without moving.
    fileprivate func darkPatch(_ on: Bool) -> some View {
        background { if on { Theme.Palette.popoverBackground.padding(-3) } }
    }

    /// Terminal's square border around a control that has none in Default.
    @ViewBuilder func terminalBorder() -> some View {
        if Theme.isTerminal { overlay(Rectangle().strokeBorder(Theme.Palette.borderStrong)) } else { self }
    }
}

/// Terminal's "Sidebar" and "Main Content": a hairline box with its name on the
/// top edge. Always applied, so a theme switch keeps the content's state.
struct PaneFrame: ViewModifier {
    let title: String
    var colour: Color?
    var fill = Theme.Palette.sidebarBackground

    func body(content: Content) -> some View {
        content
            .overlay {
                if Theme.isTerminal { Rectangle().strokeBorder(colour ?? Theme.Palette.border).allowsHitTesting(false) }
            }
            .overlay(alignment: .topLeading) {
                if Theme.isTerminal {
                    Text("─ \(title) ─")
                        .font(colour == nil ? Theme.Typeface.secondary : Theme.Typeface.secondary.weight(.bold))
                        .foregroundStyle(colour ?? Theme.Palette.textSecondary)
                        .lineLimit(1)
                        .padding(.horizontal, 4.zoomed)
                        .background(fill)
                        .padding(.leading, 8.zoomed)
                        // Half above the border.
                        .offset(y: -9.zoomed)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .padding(.top, Theme.isTerminal ? 12.zoomed : 0)
    }
}

/// Small borderless icon button (refresh, favourite, remove…).
struct IconButtonStyle: ButtonStyle {
    var tint: Color = Theme.Palette.textMuted
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.font(11.5, .medium))
            .foregroundStyle(hovering ? Theme.Palette.textPrimary : tint)
            .frame(width: 24.zoomed, height: 24.zoomed)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.corner(12), style: .circular)
                .fill(hovering ? Theme.Palette.hover : .clear))
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.corner(12), style: .circular))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.85 : 1)
            .onHover { hovering = $0 }
            .motion(Theme.Motion.quick, value: hovering)
            .motion(Theme.Motion.quick, value: configuration.isPressed)
    }
}

/// Subtle text button ("Browse…", "Show all").
struct QuietButtonStyle: ButtonStyle {
    @State private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Typeface.secondary)
            .foregroundStyle(hovering ? Theme.Palette.textPrimary : Theme.Palette.textSecondary)
            .padding(.horizontal, 8.zoomed)
            .frame(height: 24.zoomed)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.corner(6), style: .continuous)
                .fill(hovering ? Theme.Palette.hover : .clear))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.7 : 1)
            .onHover { hovering = $0 }
            .motion(Theme.Motion.quick, value: hovering)
    }
}

/// Figma's hairline border, which the system's divider does not match.
struct Hairline: View {
    let axis: Axis
    init(_ axis: Axis) { self.axis = axis }

    var body: some View {
        Theme.Palette.border
            .frame(width: axis == .vertical ? 1 : nil, height: axis == .horizontal ? 1 : nil)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Figma's "Header": a row at the top edge of the window, which also moves it.
struct WindowHeader: ViewModifier {
    /// Not on First Run, where Figma has no line.
    var line = true
    static var height: CGFloat { 40.zoomed }
    /// The room that the window's buttons take without the sidebar.
    static let buttonsWidth: CGFloat = 72

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .background { (Theme.isTerminal ? Theme.Palette.sidebarBackground : Theme.Palette.windowBackground).gesture(WindowDragGesture()) }
            .overlay(alignment: .bottom) { if line { Hairline(.horizontal) } }
    }
}

struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text)
            .font(Theme.Typeface.sectionLabel)
            .foregroundStyle(Theme.Palette.textMuted)
            .padding(.horizontal, 10.zoomed)
            .padding(.top, 8.zoomed)
            .padding(.bottom, 4.zoomed)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

struct KeyHint: View {
    let keys: String
    let label: String
    /// Figma's "Keycap": the keys in a small box, the label muted.
    var boxed = false
    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            if boxed {
                Text(keys)
                    .font(Theme.Typeface.key)
                    .padding(.horizontal, 6.zoomed)
                    .padding(.vertical, 1.zoomed)
                    .background(RoundedRectangle(cornerRadius: Theme.Radius.corner(4))
                        .fill(Theme.Palette.popoverBackground))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.corner(4))
                        .strokeBorder(Theme.Palette.border))
                Text(label).font(Theme.Typeface.caption).foregroundStyle(Theme.Palette.textMuted)
            } else {
                Text(keys)
                Text(label)
            }
        }
        .font(Theme.Typeface.control)
        .foregroundStyle(Theme.Palette.textSecondary)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

/// Small rounded tile holding a brand glyph.
struct AgentTile: View {
    let agent: AgentID
    var size: CGFloat = 26
    var body: some View {
        let glyph = size * 0.6, radius = Theme.Radius.corner(size * 0.28), size = size.zoomed
        BrandGlyph(mark: agent.mark, color: agent.accent, size: glyph)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(agent.accent.opacity(0.12)))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(agent.accent.opacity(0.22), lineWidth: 0.75))
    }
}

/// Row used inside picker popovers.
struct PickerRowView<Leading: View, Trailing: View>: View {
    let title: String
    var titleColor: Color? = nil
    var subtitle: String? = nil
    var tag: String? = nil
    var tagColor: Color = Theme.Palette.textSecondary
    var isSelected = false
    var isHighlighted = false
    var isEnabled = true
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing

    /// Terminal turns the row with the keyboard light, with dark text.
    /// A coloured title, such as a dangerous mode's, keeps its colour on a dark row.
    private var inverted: Bool { isHighlighted && Theme.isTerminal && titleColor == nil }
    private func ink(_ color: Color) -> Color { inverted ? Theme.Palette.onAccent : color }

    var body: some View {
        if Theme.isTerminal { line } else { standard }
    }

    private var line: some View {
        HStack(spacing: 8.zoomed) {
            Text("✓").foregroundStyle(ink(Theme.Palette.success)).opacity(isSelected ? 1 : 0).frame(width: 12.zoomed)
            Text(title).fontWeight(.bold)
                .foregroundStyle(ink(isEnabled ? titleColor ?? Theme.Palette.textPrimary : Theme.Palette.textMuted))
                .lineLimit(1)
                .frame(minWidth: 64.zoomed, alignment: .leading)
                .layoutPriority(1)
            Text(subtitle ?? "").foregroundStyle(ink(Theme.Palette.textSecondary)).lineLimit(1)
            Spacer(minLength: 0)
            if let tag { Text(tag).foregroundStyle(ink(tagColor)).fixedSize() }
            trailing().darkPatch(inverted)
        }
        .font(Theme.Typeface.secondary)
        .padding(.horizontal, 8.zoomed)
        .frame(height: 26.zoomed)
        .background(inverted ? Theme.Palette.textPrimary : .clear)
        .overlay {
            if isHighlighted && !inverted { Rectangle().strokeBorder(Theme.Palette.textPrimary) }
        }
        .contentShape(Rectangle())
        .help(subtitle ?? "")
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var standard: some View {
        HStack(spacing: 10.zoomed) {
            leading().darkPatch(inverted)
            VStack(alignment: .leading, spacing: 2.zoomed) {
                HStack(spacing: 6.zoomed) {
                    Text(title)
                        .font(Theme.Typeface.control)
                        .foregroundStyle(ink(isEnabled ? titleColor ?? Theme.Palette.textPrimary : Theme.Palette.textMuted))
                        .lineLimit(1)
                    if let tag {
                        Text(tag)
                            .font(Theme.font(10, .medium))
                            .foregroundStyle(ink(tagColor))
                            .fixedSize()
                    }
                }
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(Theme.Typeface.caption)
                        .foregroundStyle(ink(Theme.Palette.textMuted))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(subtitle)
                }
            }
            Spacer(minLength: 8.zoomed)
            trailing().darkPatch(inverted)
            Image(systemName: "checkmark")
                .font(Theme.font(11, .semibold))
                .foregroundStyle(ink(Theme.isTerminal ? Theme.Palette.success : Theme.Palette.textPrimary))
                .opacity(isSelected ? 1 : 0)
                .frame(width: 14.zoomed)
        }
        .padding(.horizontal, 10.zoomed)
        .padding(.vertical, (subtitle == nil ? 7 : 6).zoomed)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous)
            .fill(inverted ? Theme.Palette.textPrimary : isHighlighted ? Theme.Palette.rowHighlight : .clear))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

extension PickerRowView where Leading == EmptyView {
    init(title: String, subtitle: String? = nil, tag: String? = nil, tagColor: Color = Theme.Palette.textSecondary,
         isSelected: Bool = false, isHighlighted: Bool = false,
         isEnabled: Bool = true, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.init(title: title, subtitle: subtitle, tag: tag, tagColor: tagColor, isSelected: isSelected,
                  isHighlighted: isHighlighted, isEnabled: isEnabled, leading: { EmptyView() }, trailing: trailing)
    }
}

/// Puts views side by side and starts a new line before one is cut.
struct WrappingRow: Layout {
    var spacing: CGFloat = 9
    /// The last view stays at the right edge of the last line.
    var lastAtEdge = true

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let frames = frames(subviews.map { size($0, width) }, width: width)
        return CGSize(width: width.isFinite ? width : frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = frames(subviews.map { size($0, bounds.width) }, width: bounds.width)
        for (view, frame) in zip(subviews, frames) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                       proposal: ProposedViewSize(frame.size))
        }
    }

    /// Only a view wider than a whole line gets less than its own width.
    private func size(_ view: LayoutSubview, _ width: CGFloat) -> CGSize {
        let ideal = view.sizeThatFits(.unspecified)
        return ideal.width <= width ? ideal : view.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    /// Views of one line are centred on each other.
    func frames(_ sizes: [CGSize], width: CGFloat) -> [CGRect] {
        var lines: [[Int]] = [[]]
        var x: CGFloat = 0
        for (index, size) in sizes.enumerated() {
            if x > 0, x + size.width > width { lines.append([]); x = 0 }
            lines[lines.count - 1].append(index)
            x += size.width + spacing
        }
        var frames = [CGRect](repeating: .zero, count: sizes.count)
        var y: CGFloat = 0
        for line in lines {
            let height = line.map { sizes[$0].height }.max() ?? 0
            x = 0
            for index in line {
                let atEdge = lastAtEdge && index == sizes.count - 1 && width.isFinite
                frames[index] = CGRect(origin: CGPoint(x: atEdge ? width - sizes[index].width : x,
                                                       y: y + (height - sizes[index].height) / 2), size: sizes[index])
                x += sizes[index].width + spacing
            }
            y += height + spacing
        }
        return frames
    }
}

/// Tiny 4-bar meter used for effort levels instead of mixed pictograms.
struct EffortMeter: View {
    /// 0 = default (no bars filled), 1…5 filled bars.
    let level: Int
    var tint: Color = Theme.Palette.textSecondary
    var body: some View {
        HStack(alignment: .bottom, spacing: 2.zoomed) {
            ForEach(0..<5, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1.zoomed)
                    .fill(i < level ? tint : Theme.Palette.borderStrong)
                    .frame(width: 2.5.zoomed, height: (4 + CGFloat(i) * 2.5).zoomed)
            }
        }
        .frame(width: 20.zoomed, height: 16.zoomed, alignment: .bottom)
        .accessibilityHidden(true)
    }

    static func level(for id: String?) -> Int {
        switch id {
        case nil: return 0
        case "minimal": return 1
        case "low": return 1
        case "medium": return 2
        case "high": return 3
        case "xhigh": return 4
        default: return 5
        }
    }
}

struct Divider1: View {
    var body: some View {
        Rectangle().fill(Theme.Palette.divider).frame(height: 1).padding(.vertical, 4.zoomed).padding(.horizontal, 6.zoomed)
    }
}

/// Container for every dropdown panel: solid elevated surface, hairline
/// border and soft shadow. Scrolls only when the content doesn't fit.
struct PopoverSurface<Content: View>: View {
    var width: CGFloat = 300
    var border = Theme.Palette.border
    @ViewBuilder var content: () -> Content

    private var stack: some View {
        VStack(alignment: .leading, spacing: 0, content: content).padding(6.zoomed)
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            stack
            ScrollView(.vertical) { stack }.scrollIndicators(.automatic)
        }
        .frame(maxWidth: width.zoomed) // less where the window is narrower
        .background(RoundedRectangle(cornerRadius: Theme.Radius.popover, style: .continuous)
            .fill(Theme.Palette.popoverBackground))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.popover, style: .continuous)
            .strokeBorder(border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.popover, style: .continuous))
        .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
    }
}

/// Anchors used to position in-window dropdown panels under their controls.
struct PopoverAnchorKey: PreferenceKey {
    static let defaultValue: [PopoverKind: Anchor<CGRect>] = [:]
    static func reduce(value: inout [PopoverKind: Anchor<CGRect>], nextValue: () -> [PopoverKind: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    func popoverAnchor(_ kind: PopoverKind) -> some View {
        anchorPreference(key: PopoverAnchorKey.self, value: .bounds) { [kind: $0] }
    }
}

/// Keyboard navigation for a list of `count` rows.
struct ListKeyboardNavigation: ViewModifier {
    let count: Int
    @Binding var highlighted: Int
    var onSelect: (Int) -> Void
    var onDigit: ((Int) -> Void)? = nil
    var onClose: () -> Void

    func body(content: Content) -> some View {
        content
            .onKeyPress(.downArrow) { move(1) }
            .onKeyPress(.upArrow) { move(-1) }
            .onKeyPress(.return) {
                guard count > 0 else { return .ignored }
                onSelect(highlighted); return .handled
            }
            .onKeyPress(.escape) { onClose(); return .handled }
            .onKeyPress(characters: .decimalDigits, phases: .down) { press in
                guard let onDigit, let digit = Int(press.characters), digit >= 1 else { return .ignored }
                onDigit(digit); return .handled
            }
    }

    private func move(_ delta: Int) -> KeyPress.Result {
        guard count > 0 else { return .ignored }
        highlighted = (highlighted + delta + count) % count
        return .handled
    }
}

extension View {
    func listKeyboardNavigation(count: Int, highlighted: Binding<Int>, onSelect: @escaping (Int) -> Void,
                                onDigit: ((Int) -> Void)? = nil, onClose: @escaping () -> Void) -> some View {
        modifier(ListKeyboardNavigation(count: count, highlighted: highlighted, onSelect: onSelect,
                                        onDigit: onDigit, onClose: onClose))
    }
}
