import SwiftUI
import AppKit

/// Semantic design tokens. Views never use raw hex values — only these.
/// Colours are the Dark mode of the Figma file's "Color" variables.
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

        static let success = Color(hex: 0xA6DA95)
        static let warning = Color(hex: 0xE5C890)
        static let error = Color(hex: 0xED8796)
        /// Links.
        static let focus = Color(hex: 0x8FB4FF)

        static let claudeAccent = Color(hex: 0xE88952)
        static let codexAccent = Color(hex: 0x10B981)
        static let copilotAccent = Color(hex: 0x9B7BFF)
        /// Text and icons on a provider-coloured fill.
        static let onAccent = Color(hex: 0x111318)

        static let nsWindowBackground = NSColor(windowBackground)
    }

    /// How strongly the provider's accent shows on neutral surfaces.
    enum Tint {
        static let glow = 0.105
        static let activeTab = 0.11
        static let composerBorder = 0.58
        /// Figma has 0.12, where Copilot's effort text has a contrast below 4.5.
        static let effort = 0.09
        static let effortActive = 0.18
    }

    /// 4-point spacing scale.
    enum Space {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }

    enum Radius {
        static let composer: CGFloat = 14
        static let popover: CGFloat = 12
        static let control: CGFloat = 8
        static let row: CGFloat = 8
        static let send: CGFloat = 10
        static let key: CGFloat = 4
    }

    enum Typeface {
        // Sizes and weights follow Figma's text styles; the fonts are the
        // system's, where Figma has Inter and JetBrains Mono.
        static let welcome = Font.system(size: 32, weight: .semibold)
        static let prompt = NSFont.systemFont(ofSize: 16, weight: .regular)
        static let body = Font.system(size: 14, weight: .regular)
        static let bodyMedium = Font.system(size: 14, weight: .medium)
        static let heading = Font.system(size: 14, weight: .semibold)
        static let control = Font.system(size: 13, weight: .regular)
        static let controlMedium = Font.system(size: 13, weight: .medium)
        static let secondary = Font.system(size: 12, weight: .regular)
        static let caption = Font.system(size: 11, weight: .regular)
        static let sectionLabel = Font.system(size: 11, weight: .medium)
        static let key = Font.system(size: 11, weight: .regular, design: .monospaced)
        static let path = Font.system(size: 12, weight: .regular, design: .monospaced)
    }

    enum Motion {
        static let quick = Animation.easeOut(duration: 0.12)
        static let standard = Animation.easeInOut(duration: 0.18)
    }

    static let contentWidth: CGFloat = 624
    /// The launcher also has a folder control in the message box.
    static let launcherWidth: CGFloat = 680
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
