import AppKit
import Observation
import SwiftUI

/// The size of everything AgentPier draws, in percent. One value for the whole
/// app: views read it through `Theme` and `zoomed`, and SwiftUI redraws them
/// when it changes.
@Observable
final class Zoom {
    static let range = 70...200
    static let step = 10
    /// Posted while the old size still shows, so a view can note its place.
    static let willChange = Notification.Name("AgentPierZoomWillChange")
    /// The self-check measures at 100%, whatever the user has chosen, and saves nothing.
    static let shared = CommandLine.arguments.contains("--self-check") ? Zoom(saved: nil) : Zoom(saved: PreferencesStore().data.zoom?.percent) { PreferencesStore().recordZoom($0) }

    private(set) var percent: Int
    /// Also counts a press at the limit, which shows the size too.
    private(set) var presses = 0
    @ObservationIgnored private let save: (Int) -> Void

    init(saved: Double?, save: @escaping (Int) -> Void = { _ in }) {
        percent = Self.nearest(saved)
        self.save = save
    }

    var scale: CGFloat { CGFloat(percent) / 100 }
    var canZoomIn: Bool { percent < Self.range.upperBound }
    var canZoomOut: Bool { percent > Self.range.lowerBound }

    func zoomIn() { set(percent + Self.step) }
    func zoomOut() { set(percent - Self.step) }
    func reset() { set(100) }

    private func set(_ value: Int) {
        presses += 1
        let value = min(max(value, Self.range.lowerBound), Self.range.upperBound)
        guard value != percent else { return }
        NotificationCenter.default.post(name: Self.willChange, object: self)
        percent = value
        save(value)
    }

    /// The allowed step nearest to a saved value, which may have been edited by hand.
    static func nearest(_ saved: Double?) -> Int {
        guard let saved, saved.isFinite else { return 100 }
        let value = min(max(saved, Double(range.lowerBound)), Double(range.upperBound))
        return Int((value / Double(step)).rounded()) * step
    }

    // MARK: Keyboard

    enum Command { case zoomIn, zoomOut, reset }

    /// ⌘+ needs Shift on some keyboards, so there ⌘ with the = key counts too.
    static func command(for characters: String?, _ flags: NSEvent.ModifierFlags) -> Command? {
        guard flags.contains(.command), flags.isDisjoint(with: [.option, .control]) else { return nil }
        switch characters {
        case "+": return .zoomIn
        case "=": return flags.contains(.shift) ? nil : .zoomIn
        case "-": return .zoomOut
        case "0": return .reset
        default: return nil
        }
    }

    func perform(_ command: Command) {
        switch command {
        case .zoomIn: zoomIn()
        case .zoomOut: zoomOut()
        case .reset: reset()
        }
    }

    /// Takes the keys before any window, so they work in all of them and never
    /// reach a draft or a shell, also when the zoom is at its limit.
    static func watchKeys() {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard let command = command(for: event.charactersIgnoringModifiers, event.modifierFlags) else { return event }
            shared.perform(command)
            return nil
        }
    }
}

/// The same commands in the menu bar, for the workspace and the launcher.
@MainActor
final class ZoomMenu: NSObject, NSMenuItemValidation {
    static let shared = ZoomMenu()

    var items: [NSMenuItem] {
        [("Zoom In", #selector(zoomIn), "+"), ("Zoom Out", #selector(zoomOut), "-"), ("Actual Size", #selector(reset), "0")].map {
            let item = NSMenuItem(title: $0.0, action: $0.1, keyEquivalent: $0.2)
            item.target = self
            return item
        }
    }

    @objc private func zoomIn() { Zoom.shared.zoomIn() }
    @objc private func zoomOut() { Zoom.shared.zoomOut() }
    @objc private func reset() { Zoom.shared.reset() }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(zoomIn): Zoom.shared.canZoomIn
        case #selector(zoomOut): Zoom.shared.canZoomOut
        default: Zoom.shared.percent != 100
        }
    }
}

// MARK: Sizes

extension CGFloat {
    /// A size at 100%, at the current zoom.
    var zoomed: CGFloat { self * Zoom.shared.scale }
}
extension Double { var zoomed: CGFloat { CGFloat(self).zoomed } }
extension Int { var zoomed: CGFloat { CGFloat(self).zoomed } }

extension View {
    /// For text without a font of its own, and list rows. Belongs in a view's
    /// `body`; set from outside, it would not follow the zoom.
    func zoomedDefaults() -> some View {
        let font = Theme.Typeface.standard
        return environment(\.font, font)
            .transformEnvironment(\.defaultMinListRowHeight) { $0 = $0.zoomed }
    }

    /// For system controls without text and with a fixed size: draws them larger
    /// or smaller and takes the matching room. Text would be blurred.
    func zoomedControl() -> some View {
        let scale = Zoom.shared.scale
        return ScaledLayout(scale: scale) { scaleEffect(scale, anchor: .topLeading) }
    }
}

private struct ScaledLayout: Layout {
    let scale: CGFloat

    private func inner(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width.map { $0 / scale }, height: proposal.height.map { $0 / scale })
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(inner(proposal)) ?? .zero
        return CGSize(width: size.width * scale, height: size.height * scale)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: inner(ProposedViewSize(bounds.size)))
    }
}

/// The system's push button. It grows with its label, but its margins do not.
struct PushButton: View {
    let title: String
    var icon: String?
    let action: () -> Void

    var body: some View {
        let extra = Zoom.shared.scale - 1
        Button(action: action) {
            Group {
                if let icon { Label(title, systemImage: icon) } else { Text(title) }
            }
            .font(Theme.Typeface.standard)
            .padding(.horizontal, max(0, 7 * extra))
            .padding(.vertical, max(0, 3 * extra))
        }
        .controlSize(extra < 0 ? .small : .regular)
    }
}

/// The system's empty state, whose text has fixed sizes, at the current zoom.
struct EmptyState<Actions: View>: View {
    let title: String
    let icon: String
    let text: String
    @ViewBuilder let actions: Actions

    var body: some View {
        if Theme.isTerminal {
            VStack(alignment: .leading, spacing: 4.zoomed) {
                Text(title).font(Theme.font(12, .bold)).foregroundStyle(Theme.Palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(text).font(Theme.Typeface.secondary).foregroundStyle(Theme.Palette.textMuted)
                actions
            }
            .padding(Theme.Space.sm)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else if Zoom.shared.percent == 100 {
            ContentUnavailableView { Label(title, systemImage: icon) } description: { Text(text) } actions: { actions }
        } else {
            VStack(spacing: Theme.Space.sm) {
                Image(systemName: icon).font(Theme.font(36)).foregroundStyle(.secondary).accessibilityHidden(true)
                Text(title).font(Theme.font(17, .bold)).accessibilityAddTraits(.isHeader)
                Text(text).font(Theme.font(11)).foregroundStyle(.secondary)
                actions
            }
            .multilineTextAlignment(.center)
            .padding(Theme.Space.md)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// The new size, for a moment after each zoom.
struct ZoomIndicator: View {
    private let zoom = Zoom.shared
    @State private var visible = false

    var body: some View {
        Text("\(zoom.percent)%")
            .font(Theme.Typeface.controlMedium)
            .monospacedDigit()
            .foregroundStyle(Theme.Palette.textPrimary)
            .padding(.horizontal, Theme.Space.sm)
            .frame(height: 32.zoomed)
            .background(Theme.Palette.popoverBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Theme.Palette.borderStrong))
            .opacity(visible ? 1 : 0)
            .motion(value: visible)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            // A further press starts the time again.
            .task(id: zoom.presses) {
                guard zoom.presses > 0 else { return }
                visible = true
                AccessibilityNotification.Announcement("Zoom \(zoom.percent)%").post()
                do { try await Task.sleep(for: .seconds(1.2)) } catch { return }
                visible = false
            }
    }
}
