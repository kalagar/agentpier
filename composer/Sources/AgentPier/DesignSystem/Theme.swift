import SwiftUI
import AppKit

/// Semantic design tokens. Views never use raw hex values — only these.
/// Colours are the Dark mode of the Figma file's "Color" variables.
/// Sizes are written for 100% and follow the app's zoom.
enum Theme {
    enum Palette {
        static let windowBackground = Color(hex: 0x15171C)
        /// The sidebar, and recessed areas such as code boxes.
        static let sidebarBackground = Color(hex: 0x111318)
        static let elevated = Color(hex: 0x1D2027)
        static let composerBackground = elevated
        static let popoverBackground = Color(hex: 0x232730)
        static let hover = Color(hex: 0x262A33)
        static let selection = Color(hex: 0x2D323D)
        /// Highlight for rows drawn on the native (vibrant) popover material.
        static let rowHighlight = Color.white.opacity(0.08)

        static let textPrimary = Color(hex: 0xECEEF2)
        static let textSecondary = Color(hex: 0xA4AAB6)
        static let textMuted = Color(hex: 0x7F8694)
        static let textPlaceholder = textMuted

        static let border = Color(hex: 0x2A2E37)
        static let borderStrong = Color(hex: 0x3A404C)
        static let divider = border
        /// Over the workspace while the search is open.
        static let scrim = Color.black.opacity(0.6)

        static let success = Color(hex: 0xA6DA95)
        static let warning = Color(hex: 0xE5C890)
        static let error = Color(hex: 0xED8796)
        /// Behind the changed lines of a file.
        static let addedTint = success.opacity(0.08)
        static let removedTint = error.opacity(0.08)
        /// Links.
        static let focus = Color(hex: 0x8FB4FF)
        /// Other colours in code are `success`, `warning` and `focus`.
        static let codeKeyword = Color(hex: 0xCBA6F7)

        /// Named and ordered by `AccountColour`.
        static let accountOrange = Color(hex: 0xE88952)
        static let accountYellow = Color(hex: 0xE0B83F)
        static let accountGreen = Color(hex: 0x10B981)
        static let accountBlue = Color(hex: 0x38BDF8)
        static let accountPurple = Color(hex: 0x9B7BFF)
        static let accountPink = Color(hex: 0xF07AB8)
        static let accountSilver = Color(hex: 0xC3C9D4)
        /// Text and icons on a fill in an account's colour.
        static let onAccent = Color(hex: 0x111318)

        static let nsWindowBackground = NSColor(windowBackground)
    }

    /// How strongly the account's colour shows on neutral surfaces.
    enum Tint {
        static let glow = 0.105
        /// The border of a tab that is not selected.
        static let tabBorder = 0.55
        static let composerBorder = 0.58
        /// Figma has 0.12, where purple effort text has a contrast below 4.5.
        static let effort = 0.09
        static let effortActive = 0.18
    }

    /// 4-point spacing scale.
    enum Space {
        static var xxs: CGFloat { 4.zoomed }
        static var xs: CGFloat { 8.zoomed }
        static var sm: CGFloat { 12.zoomed }
        static var md: CGFloat { 16.zoomed }
        static var lg: CGFloat { 24.zoomed }
        static var xl: CGFloat { 32.zoomed }
        static var xxl: CGFloat { 48.zoomed }
    }

    enum Radius {
        static var composer: CGFloat { 14.zoomed }
        static var popover: CGFloat { 12.zoomed }
        static var control: CGFloat { 8.zoomed }
        static var row: CGFloat { 8.zoomed }
        static var send: CGFloat { 10.zoomed }
        static var key: CGFloat { 4.zoomed }
    }

    enum Typeface {
        // Sizes and weights follow Figma's text styles; the fonts are the
        // system's, where Figma has Inter and JetBrains Mono.
        static var welcome: Font { .system(size: 32.zoomed, weight: .semibold) }
        static var prompt: NSFont { .systemFont(ofSize: 16.zoomed, weight: .regular) }
        /// For text without a font of its own. Nil at 100%, so the system's stays.
        static var standard: Font? { Zoom.shared.percent == 100 ? nil : .system(size: 13.zoomed) }
        /// `body`, for a text view.
        static var message: NSFont { .systemFont(ofSize: 14.zoomed, weight: .regular) }
        /// An answer's text, or a heading of level 1 to 6. Figma draws level 2.
        static func answer(heading level: Int) -> NSFont {
            guard level > 0 else { return message }
            return .systemFont(ofSize: [24, 20, 16, 14, 14, 14][min(level, 6) - 1].zoomed, weight: .semibold)
        }
        static var body: Font { .system(size: 14.zoomed, weight: .regular) }
        static var bodyMedium: Font { .system(size: 14.zoomed, weight: .medium) }
        static var heading: Font { .system(size: 14.zoomed, weight: .semibold) }
        static var control: Font { .system(size: 13.zoomed, weight: .regular) }
        static var controlMedium: Font { .system(size: 13.zoomed, weight: .medium) }
        static var controlSemibold: Font { .system(size: 13.zoomed, weight: .semibold) }
        static var secondary: Font { .system(size: 12.zoomed, weight: .regular) }
        static var caption: Font { .system(size: 11.zoomed, weight: .regular) }
        static var sectionLabel: Font { .system(size: 11.zoomed, weight: .medium) }
        static var key: Font { .system(size: 11.zoomed, weight: .regular, design: .monospaced) }
        static var path: Font { .system(size: 12.zoomed, weight: .regular, design: .monospaced) }
    }

    /// A symbol, or text with a size of its own.
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size.zoomed, weight: weight) }

    enum Motion {
        static let quick = Animation.easeOut(duration: 0.12)
        static let standard = Animation.easeInOut(duration: 0.18)
    }

    static var contentWidth: CGFloat { 624.zoomed }
    /// The launcher also has a folder control in the message box.
    static var launcherWidth: CGFloat { 680.zoomed }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

/// Animation helper that honours the system Reduce Motion setting.
struct MotionAware: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animation: Animation
    let value: AnyHashable
    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
}

extension View {
    func motion<V: Hashable>(_ animation: Animation = Theme.Motion.standard, value: V) -> some View {
        modifier(MotionAware(animation: animation, value: AnyHashable(value)))
    }
}

func withMotion(_ animation: Animation = Theme.Motion.standard, _ body: () -> Void) {
    if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
        body()
    } else {
        withAnimation(animation, body)
    }
}
