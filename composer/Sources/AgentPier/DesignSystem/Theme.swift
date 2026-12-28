import AppKit
import SwiftUI

/// Semantic design tokens. Views never use raw hex values — only these.
/// Colours are the Dark mode of the Figma file's "Color" variables.
/// Sizes are written for 100% and follow the app's zoom.
enum Theme {
    enum Style: String, CaseIterable, Codable {
        case standard = "default"
        case terminal

        init(from decoder: Decoder) throws {
            let value = try decoder.singleValueContainer()
            self = (try? value.decode(String.self)).flatMap(Self.init(rawValue:)) ?? .standard
        }
    }

    @Observable final class Choice {
        static let shared = Choice()
        var style = PreferencesStore().data.theme ?? .standard {
            // Fonts change the height of messages, as a zoom does: the chat holds its place.
            willSet { if newValue != style { NotificationCenter.default.post(name: Zoom.willChange, object: nil) } }
            didSet { PreferencesStore().recordTheme(style) }
        }
    }

    static var isTerminal: Bool { Choice.shared.style == .terminal }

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
        static var addedTint: Color { isTerminal ? Color(hex: 0x1B2B22) : success.opacity(0.08) }
        static var removedTint: Color { isTerminal ? Color(hex: 0x2D1B22) : error.opacity(0.08) }
        /// Links.
        static let focus = Color(hex: 0x8FB4FF)
        /// Other colours in code are `success`, `warning` and `focus`.
        static let codeKeyword = Color(hex: 0xCBA6F7)

        /// Named and ordered by `AccountColour`.
        static let accountOrange = Color(hex: 0xE88952)
        static let accountYellow = Color(hex: 0xE0B83F)
        static let accountGreen = Color(hex: 0x10A37F)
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
        static var tabGap: CGFloat { isTerminal ? 0 : xxs }
        static var itemGap: CGFloat { isTerminal ? 4.zoomed : xs }
        static var xxs: CGFloat { 4.zoomed }
        static var xs: CGFloat { 8.zoomed }
        static var sm: CGFloat { 12.zoomed }
        static var md: CGFloat { 16.zoomed }
        static var lg: CGFloat { 24.zoomed }
        static var xl: CGFloat { 32.zoomed }
        static var xxl: CGFloat { 48.zoomed }
    }

    enum Radius {
        static func corner(_ size: CGFloat) -> CGFloat { isTerminal ? 0 : size.zoomed }
        static var composer: CGFloat { corner(14) }
        static var popover: CGFloat { corner(12) }
        static var control: CGFloat { corner(8) }
        static var row: CGFloat { corner(8) }
        static var send: CGFloat { corner(10) }
        static var key: CGFloat { corner(4) }
    }

    enum Typeface {
        // Sizes and weights follow Figma's text styles.
        static var welcome: Font { font(32, .semibold) }
        static var prompt: NSFont { text(16) }
        /// For text without a font of its own.
        static var standard: Font { font(13) }
        /// `body`, for a text view.
        static var message: NSFont { text(14) }
        /// An answer's text, or a heading of level 1 to 6. Figma draws level 2.
        static func answer(heading level: Int) -> NSFont {
            guard level > 0 else { return message }
            return text([24, 20, 16, 14, 14, 14][min(level, 6) - 1], .semibold)
        }
        static var body: Font { font(14) }
        static var bodyMedium: Font { font(14, .medium) }
        static var heading: Font { font(14, .semibold) }
        static var control: Font { font(13) }
        static var controlMedium: Font { font(13, .medium) }
        static var controlSemibold: Font { font(13, .semibold) }
        static var secondary: Font { font(12) }
        static var caption: Font { font(11) }
        static var sectionLabel: Font { font(11, .medium) }
        static var key: Font { mono(11) }
        static var path: Font { mono(12) }

        /// Inter, or JetBrains Mono in Terminal, for a text view.
        static func text(_ size: CGFloat, _ weight: Font.Weight = .regular) -> NSFont {
            let system: NSFont.Weight =
                weight == .medium
                ? .medium : weight == .semibold ? .semibold : weight == .bold ? .bold : .regular
            if isTerminal {
                guard let mono = NSFont(name: jetBrains, size: size.zoomed) else {
                    return .monospacedSystemFont(ofSize: size.zoomed, weight: system)
                }
                if weight == .medium { return NSFont(name: "JetBrainsMono-Medium", size: size.zoomed) ?? mono }
                return weight == .semibold || weight == .bold
                    ? NSFontManager.shared.convert(mono, toHaveTrait: .boldFontMask) : mono
            }
            return hasInter
                ? NSFont(name: inter(weight), size: size.zoomed)!
                : .systemFont(ofSize: size.zoomed, weight: system)
        }

        /// JetBrains Mono, for a text view.
        static func code(_ size: CGFloat) -> NSFont {
            NSFont(name: jetBrains, size: size.zoomed)
                ?? .monospacedSystemFont(ofSize: size.zoomed, weight: .regular)
        }

        fileprivate static func mono(_ size: CGFloat) -> Font {
            hasJetBrains
                ? .custom(jetBrains, fixedSize: size.zoomed)
                : .system(size: size.zoomed, design: .monospaced)
        }

        fileprivate static func inter(_ weight: Font.Weight) -> String {
            switch weight {
            case .medium: "Inter-Medium"
            case .semibold: "Inter-SemiBold"
            case .bold: "Inter-Bold"
            default: "Inter-Regular"
            }
        }

        // The installer adds JetBrains Mono to the Mac's fonts.
        private static let jetBrains = "JetBrainsMono-Regular"
        private static let hasJetBrains = NSFont(name: jetBrains, size: 12) != nil

        /// Inter comes with the app. Without it, the system's font is used.
        static let hasInter: Bool = {
            var folder = Bundle.main.resourceURL?.appending(path: "Fonts")
            #if DEBUG
                // `swift run` has no app bundle.
                if folder.map({ !FileManager.default.fileExists(atPath: $0.path) }) ?? true {
                    folder =
                        URL(filePath: #filePath).appending(path: "../../../../Support/Fonts")
                        .standardizedFileURL
                }
            #endif
            let files =
                folder.flatMap {
                    try? FileManager.default.contentsOfDirectory(
                        at: $0, includingPropertiesForKeys: nil)
                } ?? []
            for file in files where file.pathExtension == "ttf" {
                CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
            }
            return [Font.Weight.regular, .medium, .semibold, .bold].allSatisfy {
                NSFont(name: inter($0), size: 12) != nil
            }
        }()
    }

    /// A symbol, or text with a size of its own.
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        if isTerminal { return Typeface.mono(size).weight(weight) }
        return Typeface.hasInter
            ? .custom(Typeface.inter(weight), fixedSize: size.zoomed)
            : .system(size: size.zoomed, weight: weight)
    }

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
        self.init(
            .sRGB,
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
    func motion<V: Hashable>(_ animation: Animation = Theme.Motion.standard, value: V) -> some View
    {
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
