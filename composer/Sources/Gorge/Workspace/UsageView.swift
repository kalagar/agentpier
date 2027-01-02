import Observation
import SwiftUI

private typealias Palette = Theme.Palette

@MainActor
@Observable
final class UsageModel {
    enum State {
        case loading
        case loaded(Usage)
        case failed(String)
    }

    let agent: AgentID
    private(set) var state = State.loading
    /// Also while the last values still show.
    private(set) var reading = false
    /// When the last read ended, also a failed one.
    @ObservationIgnored private var readAt: Date?
    @ObservationIgnored private let load: (AgentID) async throws -> Usage

    init(agent: AgentID, load: @escaping (AgentID) async throws -> Usage = Usage.load) {
        self.agent = agent
        self.load = load
    }

    func refresh() async {
        guard !reading else { return }
        reading = true
        defer {
            reading = false
            readAt = .now
        }
        // Old values must not pass for current ones, so a failure replaces them.
        do { state = .loaded(try await load(agent)) } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func isOlder(than age: TimeInterval) -> Bool {
        readAt.map { Date.now.timeIntervalSince($0) >= age } ?? false
    }

    var usage: Usage? { if case .loaded(let usage) = state { usage } else { nil } }
}

/// Figma's "04n Usage / Claude", "04o Usage / Codex" and "04p Usage / States".
struct UsageView: View {
    let model: UsageModel
    let onClose: () -> Void
    @State private var week = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.popover)
        ZStack {
            Color.clear.contentShape(Rectangle()).onTapGesture(perform: onClose)
                .accessibilityHidden(true)
            VStack(spacing: 20.zoomed) {
                header.padding(.horizontal, Theme.Space.lg)
                // Scrolls where the window is too low.
                ViewThatFits(in: .vertical) {
                    content
                    ScrollView { content }
                }
            }
            .padding(.vertical, Theme.Space.lg)
            .frame(maxWidth: 600.zoomed)
            .background { shape.fill(Palette.popoverBackground).onTapGesture {} }
            // On a shape alone, or every text inside would cast it too. Figma's spread is -12.
            .background {
                shape.inset(by: 12.zoomed).fill(Palette.popoverBackground).shadow(
                    color: .black.opacity(0.25), radius: 25.zoomed, y: 25.zoomed)
            }
            .overlay { shape.strokeBorder(Palette.borderStrong).allowsHitTesting(false) }
            .padding(Theme.Space.md)
        }
        .zoomedDefaults()
        .ignoresSafeArea()
        .task { await model.refresh() }
    }

    private var header: some View {
        HStack(spacing: Theme.Space.sm) {
            BrandGlyph(mark: model.agent.mark, color: model.agent.accent, size: 20)
            VStack(alignment: .leading, spacing: 0) {
                Text("Usage").font(Theme.font(15, .semibold)).tracking(-0.15.zoomed)
                    .foregroundStyle(Palette.textPrimary)
                    .frame(height: 23.zoomed)
                    .accessibilityAddTraits(.isHeader)
                Text(
                    [model.agent.label, model.usage?.plan.map { "\($0) plan" }].compactMap { $0 }
                        .joined(separator: " · ")
                )
                .font(Theme.Typeface.secondary).foregroundStyle(Palette.textSecondary)
                .lineLimit(1)
                .frame(height: 18.zoomed)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: Theme.Space.xxs) {
                Button {
                    Task { await model.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .opacity(model.reading ? 0.4 : 1)
                .disabled(model.reading)
                .help("Refresh")
                .accessibilityLabel("Refresh")
                Button(action: onClose) { Image(systemName: "xmark") }
                    .keyboardShortcut(.cancelAction)
                    .help("Close (esc)")
                    .accessibilityLabel("Close")
            }
            .buttonStyle(PlainIconStyle())
        }
    }

    @ViewBuilder
    private var content: some View {
        Group {
            switch model.state {
            case .loading:
                HStack(spacing: Theme.Space.xs) {
                    ProgressView().controlSize(.small).zoomedControl()
                    message("Reading usage…")
                }
                .frame(height: 135.zoomed)
            case .failed(let reason):
                VStack(spacing: Theme.Space.sm) {
                    message(reason).multilineTextAlignment(.center)
                    Button("Try Again") { Task { await model.refresh() } }
                        .buttonStyle(AccountButtonStyle(agent: model.agent, secondary: true))
                        .disabled(model.reading)
                }
                .frame(minHeight: 135.zoomed)
            case .loaded(let usage):
                VStack(alignment: .leading, spacing: 20.zoomed) {
                    limits(usage.limits)
                    if let day = usage.day, let last = usage.week {
                        activity(week ? last : day)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Theme.Space.lg)
    }

    private func message(_ text: String) -> some View {
        Text(text).font(Theme.Typeface.control).foregroundStyle(Palette.textSecondary)
    }

    // MARK: Limits

    private func limits(_ limits: [Usage.Limit]) -> some View {
        VStack(spacing: Theme.Space.sm) {
            ForEach(Array(stride(from: 0, to: limits.count, by: 2)), id: \.self) { index in
                HStack(spacing: Theme.Space.sm) {
                    ForEach(limits[index..<min(index + 2, limits.count)]) {
                        LimitCard(limit: $0, accent: model.agent.accent)
                    }
                }
            }
        }
    }

    // MARK: What used it

    @ViewBuilder
    private func activity(_ activity: Usage.Activity) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(spacing: Theme.Space.sm) {
                VStack(alignment: .leading, spacing: 2.zoomed) {
                    Text("What used it").font(Theme.Typeface.heading).foregroundStyle(
                        Palette.textPrimary
                    )
                    .frame(height: 21.zoomed)
                    .accessibilityAddTraits(.isHeader)
                    Text(
                        "\(activity.requests) request\(activity.requests == 1 ? "" : "s") in \(activity.sessions) session\(activity.sessions == 1 ? "" : "s")"
                    )
                    .font(Theme.Typeface.caption).foregroundStyle(Palette.textMuted)
                    .frame(height: 17.zoomed)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                TimeChoice(week: $week)
            }
            if !activity.tips.isEmpty { tips(activity.tips) }
        }
        let outside = (activity.plugins + activity.servers).sorted { $0.percent > $1.percent }
        if !(activity.skills + outside + activity.subagents).isEmpty {
            HStack(alignment: .top, spacing: Theme.Space.lg) {
                VStack(spacing: Theme.Space.sm) {
                    ShareList(title: "Skills", shares: activity.skills, most: 6)
                }
                .frame(maxWidth: .infinity)
                VStack(spacing: Theme.Space.sm) {
                    ShareList(title: "Plugins and MCP servers", shares: outside, most: 3)
                    ShareList(title: "Subagents", shares: activity.subagents, most: 3)
                }
                .frame(maxWidth: .infinity)
            }
        }
        Text("Approximate. Only sessions on this Mac. Shares overlap.")
            .font(Theme.Typeface.caption).foregroundStyle(Palette.textMuted)
            .frame(height: 17.zoomed)
    }

    private func tips(_ tips: [Usage.Share]) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.send)
        return VStack(spacing: 0) {
            ForEach(Array(tips.enumerated()), id: \.offset) { index, tip in
                if index > 0 { Hairline(.horizontal) }
                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                    Text("\(tip.percent)%").font(Theme.Typeface.controlSemibold)
                        .frame(width: 36.zoomed, height: 20.zoomed, alignment: .leading)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(tip.name).font(Theme.Typeface.controlMedium).frame(
                            minHeight: 20.zoomed)
                        if let detail = tip.detail {
                            Text(detail.prefix(1).uppercased() + detail.dropFirst())
                                .font(Theme.Typeface.caption).foregroundStyle(Palette.textMuted)
                                .frame(minHeight: 17.zoomed)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .foregroundStyle(Palette.textPrimary)
                .padding(.horizontal, Theme.Space.md)
                .padding(.vertical, Theme.Space.xs)
                .accessibilityElement(children: .combine)
            }
        }
        .background(Palette.elevated, in: shape)
        .overlay(shape.strokeBorder(Palette.border))
    }
}

/// Figma's "Usage Limit".
private struct LimitCard: View {
    let limit: Usage.Limit
    let accent: Color

    private var warning: Color? {
        switch limit.level {
        case .normal: nil
        case .high: Palette.warning
        case .critical: Palette.error
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.send)
        VStack(alignment: .leading, spacing: 10.zoomed) {
            Text(limit.title).font(Theme.font(12, .medium)).foregroundStyle(Palette.textSecondary)
                .lineLimit(1)
                .frame(height: 18.zoomed)
            HStack(alignment: .firstTextBaseline, spacing: 6.zoomed) {
                // Figma's -0.52, and a little closer: at this size it draws Inter's narrower display shapes.
                Text("\(limit.percent)%").font(Theme.font(26, .semibold)).tracking(-1.zoomed)
                    .foregroundStyle(Palette.textPrimary)
                Text("used").font(Theme.Typeface.secondary).foregroundStyle(Palette.textMuted)
                if let warning {
                    Image(systemName: "exclamationmark.circle.fill").font(Theme.font(12))
                        .foregroundStyle(warning)
                        .accessibilityLabel("Almost used up")
                }
            }
            .frame(height: 32.zoomed)
            Meter(percent: limit.percent, color: warning ?? accent, height: 6)
            Text(limit.resetText() ?? " ").font(Theme.Typeface.caption).foregroundStyle(
                Palette.textMuted
            )
            .lineLimit(1)
            .frame(height: 17.zoomed)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Space.md)
        .background(Palette.elevated, in: shape)
        .overlay(shape.strokeBorder(Palette.border))
        .accessibilityElement(children: .combine)
    }
}

/// The limits in an account's row in Settings, as in Figma's frame 08a.
struct AccountUsage: View {
    let state: UsageModel.State
    let accent: Color

    var body: some View {
        switch state {
        case .loading:
            note("Reading usage…") { ProgressView().controlSize(.mini).zoomedControl() }
        case .failed(let reason):
            note(Usage.Unavailable().localizedDescription) {
                Image(systemName: "info.circle").accessibilityHidden(true)
            }
            .help(reason)
        case .loaded(let usage) where Theme.isTerminal:
            // One line each: "limit = ▰▰▱▱ 31% # resets …".
            VStack(alignment: .leading, spacing: 10.zoomed) {
                ForEach(usage.limits.indices, id: \.self) { line(usage.limits[$0]) }
            }
        case .loaded(let usage):
            // One column where two would cut the texts.
            ViewThatFits(in: .horizontal) {
                rows(usage.limits, columns: 2)
                rows(usage.limits, columns: 1)
            }
        }
    }

    private func line(_ limit: Usage.Limit) -> some View {
        let high = limit.level != .normal
        let filled = min(max(Int((Double(limit.percent) / 10).rounded()), 0), 10)
        return HStack(spacing: Theme.Space.xs) {
            Text(limit.title).foregroundStyle(Palette.focus).lineLimit(1).frame(width: 140.zoomed, alignment: .leading)
            Text("=").foregroundStyle(Palette.textMuted).accessibilityHidden(true)
            Text("\(Text(String(repeating: "▰", count: filled)).foregroundStyle(high ? Palette.warning : accent))\(Text(String(repeating: "▱", count: 10 - filled)).foregroundStyle(Palette.textMuted))")
                .accessibilityHidden(true)
            Text("\(limit.percent)%\(high ? " !" : "")").foregroundStyle(Palette.textPrimary)
                .accessibilityLabel("\(limit.percent)% used\(high ? ", almost used up" : "")")
            if let reset = limit.resetText() { Text("# \(reset)").foregroundStyle(Palette.textMuted).lineLimit(1) }
        }
        .font(Theme.Typeface.control)
        .accessibilityElement(children: .combine)
    }

    private func note(_ text: String, @ViewBuilder icon: () -> some View) -> some View {
        HStack(spacing: 6.zoomed) {
            icon()
            Text(text)
        }
        .font(Theme.Typeface.caption).foregroundStyle(Palette.textMuted)
        .frame(minHeight: 14.zoomed)
    }

    private func rows(_ limits: [Usage.Limit], columns: Int) -> some View {
        VStack(spacing: Theme.Space.sm) {
            ForEach(Array(stride(from: 0, to: limits.count, by: columns)), id: \.self) { index in
                HStack(alignment: .top, spacing: Theme.Space.md) {
                    ForEach(0..<columns, id: \.self) { column in
                        Group {
                            if index + column < limits.count {
                                bar(limits[index + column])
                            } else {
                                Color.clear.frame(height: 0)
                            }
                        }
                        .frame(minWidth: columns > 1 ? 180.zoomed : nil, maxWidth: .infinity)
                    }
                }
            }
        }
    }

    private func bar(_ limit: Usage.Limit) -> some View {
        let high = limit.level != .normal
        return VStack(alignment: .leading, spacing: 5.zoomed) {
            HStack(spacing: Theme.Space.xs) {
                Text(limit.title).foregroundStyle(Palette.textSecondary)
                Spacer(minLength: 0)
                Text("\(limit.percent)% used").foregroundStyle(Palette.textPrimary).layoutPriority(
                    1)
            }
            Meter(
                percent: limit.percent, color: high ? Palette.warning : accent, height: 4,
                track: Palette.border)
            HStack(spacing: 5.zoomed) {
                if high {
                    Image(systemName: "exclamationmark.triangle").font(Theme.font(10))
                        .foregroundStyle(Palette.warning)
                        .accessibilityLabel("Almost used up")
                }
                if let reset = limit.resetText() { Text(reset).foregroundStyle(Palette.textMuted) }
            }
        }
        .font(Theme.Typeface.caption)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

private struct Meter: View {
    let percent: Int
    let color: Color
    let height: CGFloat
    var track = Palette.sidebarBackground

    var body: some View {
        track
            .overlay {
                GeometryReader { area in
                    Capsule().fill(color).frame(width: area.size.width * CGFloat(percent) / 100)
                }
            }
            .frame(height: height.zoomed)
            .clipShape(Capsule())
            .accessibilityHidden(true)  // The number stands beside it.
    }
}

/// Figma's "Usage Share" rows under their title.
private struct ShareList: View {
    let title: String
    let shares: [Usage.Share]
    let most: Int

    var body: some View {
        if !shares.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(Theme.font(12, .medium)).foregroundStyle(Palette.textSecondary)
                    .frame(height: 18.zoomed)
                    .padding(.bottom, Theme.Space.xxs)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(shares.prefix(most).enumerated()), id: \.offset) { _, share in
                    HStack(spacing: Theme.Space.sm) {
                        // Without the plugin, which has a row of its own.
                        Text(share.name.split(separator: ":").last ?? "").font(Theme.Typeface.key)
                            .foregroundStyle(Palette.textPrimary)
                            .lineLimit(1).truncationMode(.middle)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Meter(percent: share.percent, color: Palette.textSecondary, height: 4)
                            .frame(width: 64.zoomed)
                        Text("\(share.percent)%").font(Theme.Typeface.sectionLabel).foregroundStyle(
                            Palette.textSecondary
                        )
                        .frame(width: 30.zoomed, alignment: .trailing)
                    }
                    .frame(height: 22.zoomed)
                    .help(share.name)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// Figma's "Segmented Control".
private struct TimeChoice: View {
    @Binding var week: Bool

    var body: some View {
        HStack(spacing: 0) {
            part("24 hours", false)
            part("7 days", true)
        }
        .padding(3.zoomed)
        .frame(width: 180.zoomed, height: 30.zoomed)
        .background(
            Palette.windowBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.control)
        )
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Palette.border))
    }

    private func part(_ title: String, _ value: Bool) -> some View {
        let chosen = week == value
        return Button {
            week = value
        } label: {
            Text(title).font(Theme.font(12, .medium))
                .foregroundStyle(chosen ? Palette.textPrimary : Palette.textSecondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    chosen ? Palette.selection : .clear,
                    in: RoundedRectangle(cornerRadius: 6.zoomed)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// Figma's plain "Icon Button".
private struct PlainIconStyle: ButtonStyle {
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control)
        configuration.label
            .font(Theme.font(13))
            .foregroundStyle(Palette.textSecondary)
            .frame(width: 28.zoomed, height: 28.zoomed)
            .background(hovering ? Palette.hover : .clear, in: shape)
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .onHover { hovering = $0 }
    }
}
