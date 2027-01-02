import AppKit
import SwiftUI

/// Semantic design tokens. Views never use raw hex values — only these.
/// Colours are the Dark and Light modes of the Figma file's "Color" variables.
/// Sizes are written for 100% and follow the app's zoom.
enum Theme {
    enum Style: String, CaseIterable, Codable {
        case standard = "default"
        case terminal
        /// foobar Agency's brand: Brand Book 2.0 (July 2023): dark neutrals, neon pink and neon blue, Exo 2.
        case foobar

        init(from decoder: Decoder) throws {
            let value = try decoder.singleValueContainer()
            self = (try? value.decode(String.self)).flatMap(Self.init(rawValue:)) ?? .standard
        }
    }

    /// Light or dark, apart from the style.
    enum Look: String, CaseIterable, Codable {
        case system, light, dark

        init(from decoder: Decoder) throws {
            let value = try decoder.singleValueContainer()
            self = (try? value.decode(String.self)).flatMap(Self.init(rawValue:)) ?? .dark
        }

        /// nil: as the Mac is.
        var appearance: NSAppearance? {
            switch self {
            case .system: nil
            case .light: NSAppearance(named: .aqua)
            case .dark: NSAppearance(named: .darkAqua)
            }
        }
    }

    /// Posted when the theme or the light or dark look changes, for colours that were copied.
    static let lookDidChange = Notification.Name("GorgeLookDidChange")

    @Observable final class Choice {
        static let shared = Choice()
        var style = PreferencesStore().data.theme ?? .standard {
            // Fonts change the height of messages, as a zoom does: the chat holds its place.
            willSet { if newValue != style { NotificationCenter.default.post(name: Zoom.willChange, object: nil) } }
            didSet {
                PreferencesStore().recordTheme(style)
                // The terminal and the diffs keep copies of the colours.
                NotificationCenter.default.post(name: Theme.lookDidChange, object: nil)
                MainActor.assumeIsolated { applyIcon() }
            }
        }
        var look = PreferencesStore().data.look ?? .dark {
            didSet {
                PreferencesStore().recordLook(look)
                MainActor.assumeIsolated { apply() }
            }
        }
        var englishFont = PreferencesStore().data.englishFont ?? Typeface.inter {
            willSet { if newValue != englishFont { NotificationCenter.default.post(name: Zoom.willChange, object: nil) } }
            didSet { PreferencesStore().recordFonts(english: englishFont, persian: persianFont) }
        }
        var persianFont = PreferencesStore().data.persianFont ?? Typeface.dorost {
            willSet { if newValue != persianFont { NotificationCenter.default.post(name: Zoom.willChange, object: nil) } }
            didSet { PreferencesStore().recordFonts(english: englishFont, persian: persianFont) }
        }
        /// Changes when any text changes its font, for views that keep what they drew.
        var typeKey: String { "\(style.rawValue)|\(englishFont)|\(persianFont)" }
        @ObservationIgnored private var watch: NSKeyValueObservation?

        /// The Dock icon while the app runs: foobar's dark mark on its pink, as on the brand's cards, else the app's own.
        @MainActor private func applyIcon() {
            guard style == .foobar, let mark = Bundle.main.image(forResource: "fA-icon_black") else {
                NSApp.applicationIconImage = nil
                return
            }
            NSApp.applicationIconImage = NSImage(size: NSSize(width: 1024, height: 1024), flipped: false) { _ in
                // The margin and corner of a macOS icon.
                let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
                NSColor(Color(hex: 0xFC01FC)).setFill()
                tile.fill()
                let height: CGFloat = 520, width = height * mark.size.width / mark.size.height
                mark.draw(in: NSRect(x: 512 - width / 2, y: 512 - height / 2, width: width, height: height))
                return true
            }
        }

        /// Gives every window the chosen look, also those opened later.
        @MainActor func apply() {
            NSApp.appearance = look.appearance
            applyIcon()
            if watch == nil {
                watch = NSApp.observe(\.effectiveAppearance) { _, _ in
                    NotificationCenter.default.post(name: Theme.lookDidChange, object: nil)
                }
            }
        }
    }

    static var isTerminal: Bool { Choice.shared.style == .terminal }
    static var isFoobar: Bool { Choice.shared.style == .foobar }

    static let neonPink = Color(hex: 0xFC01FC)
    static let neonBlue = Color(hex: 0x08E8E9)
    /// The brand pattern's two neons, blue to pink.
    static let foobarGradient = LinearGradient(
        colors: [Color(hex: 0x08E8E9), Color(hex: 0xFC01FC)],
        startPoint: .leading, endPoint: .trailing)
    /// foobar's dominant colour, behind the main action: neon pink.
    static var brandFill: LinearGradient? {
        isFoobar ? LinearGradient(colors: [Color(hex: 0xFC01FC)], startPoint: .top, endPoint: .bottom) : nil
    }
    /// On neon pink, where white is hard to read.
    static let onBrand = Color(hex: 0x12141D)

    enum Palette {
        /// The brand's "Light" neutral, as in the foobot's eye.
        static let eye = Color(hex: 0xE5E9FC)
        static var windowBackground: Color { dynamic(0x15171C, 0xFBFBFC, foobar: (0x12141D, 0xFFFFFF)) }
        /// The sidebar, and recessed areas such as code boxes.
        static var sidebarBackground: Color { dynamic(0x111318, 0xECEEF1, foobar: (0x0C0E14, 0xF1F3FD)) }
        static var elevated: Color { dynamic(0x1D2027, 0xFFFFFF, foobar: (0x1C212B, 0xFFFFFF)) }
        static var composerBackground: Color { elevated }
        static var popoverBackground: Color { dynamic(0x232730, 0xECEEF1, foobar: (0x232A33, 0xEDEDE6)) }
        static var hover: Color { dynamic(0x262A33, 0xE6E9EE, foobar: (0x2A333A, 0xE6E6DC)) }
        static var selection: Color { dynamic(0x2D323D, 0xDDE1E8, foobar: (0x3B2246, 0xFAD7FA)) }
        /// Highlight for rows drawn on the native (vibrant) popover material.
        static let rowHighlight = dynamic(0xFFFFFF, 0x000000, opacity: (0.08, 0.06))

        static var textPrimary: Color { dynamic(0xECEEF2, 0x1B1E24, foobar: (0xFFFFFF, 0x12141D)) }
        static var textSecondary: Color { dynamic(0xA4AAB6, 0x555C69, foobar: (0xCDCDBE, 0x2A333A)) }
        static var textMuted: Color { dynamic(0x7F8694, 0x555C69, foobar: (0xB0AC98, 0x4F5860)) }
        static var textPlaceholder: Color { textMuted }

        static var border: Color { dynamic(0x2A2E37, 0xDFE2E7, foobar: (0x2A333A, 0xDEDED3)) }
        static var borderStrong: Color { dynamic(0x3A404C, 0xCFD4DC, foobar: (0x45525C, 0xCDCDBE)) }
        static var divider: Color { border }
        /// Over the workspace while the search is open.
        static let scrim = dynamic(0x000000, 0x000000, opacity: (0.6, 0.25))

        static let success = dynamic(0xA6DA95, 0x2F7A2B)
        static let warning = dynamic(0xE5C890, 0x8A5A00)
        static let error = dynamic(0xED8796, 0xB3263A)
        /// Behind the changed lines of a file.
        static var addedTint: Color { isTerminal ? dynamic(0x1B2B22, 0xE8F1E7) : success.opacity(0.08) }
        static var removedTint: Color { isTerminal ? dynamic(0x2D1B22, 0xF6E7E9) : error.opacity(0.08) }
        /// Links.
        static var focus: Color { dynamic(0x8FB4FF, 0x1D56B3, foobar: (0x08E8E9, 0x006A6B)) }
        /// Other colours in code are `success`, `warning` and `focus`.
        static var codeKeyword: Color { dynamic(0xCBA6F7, 0x7A4FC0, foobar: (0xFF66FF, 0x9E009E)) }

        /// Named and ordered by `AccountColour`. Figma's light orange is 0xB4532F,
        /// which has a contrast below 4.5 on the sidebar.
        static let accountOrange = dynamic(0xE88952, 0xAD4E2C)
        static let accountYellow = dynamic(0xE0B83F, 0x7D5F00)
        static let accountGreen = dynamic(0x10A37F, 0x0A7055)
        static let accountBlue = dynamic(0x38BDF8, 0x0369A1)
        static let accountPurple = dynamic(0x9B7BFF, 0x7A4FC0)
        static let accountPink = dynamic(0xF07AB8, 0xB02A72)
        static let accountSilver = dynamic(0xC3C9D4, 0x555B66)
        /// Text and icons on a fill in an account's colour.
        static let onAccent = dynamic(0x111318, 0xFFFFFF)

        static let nsWindowBackground = NSColor(name: nil) { _ in NSColor(windowBackground) }

        /// Faded in the dark look only: faded text on a light surface is below 4.5.
        static func faded(_ colour: Color, _ opacity: Double) -> Color {
            Color(nsColor: NSColor(name: nil) { appearance in
                appearance.bestMatch(from: [.aqua, .darkAqua]) == .aqua
                    ? NSColor(colour) : NSColor(colour).withAlphaComponent(opacity)
            })
        }

        /// Follows the appearance of the view that draws it.
        private static func dynamic(_ dark: UInt32, _ light: UInt32, foobar: (dark: UInt32, light: UInt32)? = nil,
                                    opacity: (Double, Double) = (1, 1)) -> Color {
            let (dark, light) = isFoobar ? foobar ?? (dark, light) : (dark, light)
            return Color(nsColor: NSColor(name: nil) { appearance in
                let isLight = appearance.bestMatch(from: [.aqua, .darkAqua]) == .aqua
                return NSColor(Color(hex: isLight ? light : dark, opacity: isLight ? opacity.1 : opacity.0))
            })
        }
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
        static var composer: CGFloat { corner(isFoobar ? 16 : 14) }
        static var popover: CGFloat { corner(isFoobar ? 16 : 12) }
        static var control: CGFloat { corner(8) }
        static var row: CGFloat { corner(8) }
        static var send: CGFloat { corner(10) }
        /// The composer's send button only: on a card it makes an oval that cuts the text.
        static var sendButton: CGFloat { isFoobar ? corner(999) : send }
        /// A button with a fill of its own: a pill in foobar, as the brand's buttons.
        static var button: CGFloat { isFoobar ? send : control }
        static var key: CGFloat { corner(4) }
    }

    enum Typeface {
        // Sizes and weights follow Figma's text styles.
        static var welcome: Font { font(32, isFoobar ? .bold : .semibold) }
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
        static var secondaryMedium: Font { font(12, .medium) }
        static var caption: Font { font(11) }
        static var sectionLabel: Font { font(11, .medium) }
        static var key: Font { mono(11) }
        static var path: Font { mono(12) }

        static let inter = "Inter"
        static let system = "System"
        static let dorost = "Dorost Underline"
        static let vazirmatn = "Vazirmatn"

        /// The chosen English font, or JetBrains Mono in Terminal, for a text view.
        /// Persian letters come from the chosen Persian font.
        static func text(_ size: CGFloat, _ weight: Font.Weight = .regular) -> NSFont {
            withPersian(english(size.zoomed, weight))
        }

        private static func english(_ size: CGFloat, _ weight: Font.Weight) -> NSFont {
            let system: NSFont.Weight =
                weight == .medium
                ? .medium : weight == .semibold ? .semibold : weight == .bold ? .bold : .regular
            if isTerminal {
                guard let mono = NSFont(name: jetBrains, size: size) else {
                    return .monospacedSystemFont(ofSize: size, weight: system)
                }
                if weight == .medium { return NSFont(name: "JetBrainsMono-Medium", size: size) ?? mono }
                return weight == .semibold || weight == .bold
                    ? NSFontManager.shared.convert(mono, toHaveTrait: .boldFontMask) : mono
            }
            // Exo 2 is the brand's only typeface; without it, the chosen font.
            _ = hasFonts  // Registers an Exo 2 that comes with the app.
            if isFoobar, let font = installed("Exo 2", size, weight) { return font }
            let family = Choice.shared.englishFont
            if family == inter, hasFonts, let font = NSFont(name: interName(weight), size: size) { return font }
            if family != inter, family != Self.system, let font = installed(family, size, weight) { return font }
            return .systemFont(ofSize: size, weight: system)
        }

        /// The family's face nearest to the weight. nil if it was removed from the Mac.
        private static func installed(_ family: String, _ size: CGFloat, _ weight: Font.Weight) -> NSFont? {
            // `NSFontManager`'s scale, where 5 is regular.
            let level = weight == .medium ? 6 : weight == .semibold ? 8 : weight == .bold ? 9 : 5
            return NSFontManager.shared.font(withFamily: family, traits: [], weight: level, size: size)
        }

        /// The chosen Persian font at another font's size and weight, nil for the Mac's own.
        static func persian(matching font: NSFont) -> NSFont? {
            _ = hasFonts
            let family = Choice.shared.persianFont
            if family == system { return nil }
            let level = NSFontManager.shared.weight(of: font)
            let weight: Font.Weight = level >= 9 ? .bold : level >= 7 ? .semibold : level == 6 ? .medium : .regular
            // Dorost has one weight, so heavier text is Vazirmatn, as is all of it if a font is gone.
            if family != vazirmatn, family != dorost, let chosen = installed(family, font.pointSize, weight) { return chosen }
            if family == dorost, level < 7, let chosen = NSFont(name: "DorostUnderline-Regular", size: font.pointSize) { return chosen }
            let face = weight == .bold ? "Bold" : weight == .semibold ? "SemiBold" : weight == .medium ? "Medium" : "Regular"
            return NSFont(name: "Vazirmatn-\(face)", size: font.pointSize)
        }

        /// For text that is not given a font per run: the Persian one is tried first for its letters.
        private static func withPersian(_ font: NSFont) -> NSFont {
            guard let persian = persian(matching: font) else { return font }
            let descriptor = font.fontDescriptor.addingAttributes([.cascadeList: [persian.fontDescriptor]])
            return NSFont(descriptor: descriptor, size: font.pointSize) ?? font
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

        private static func interName(_ weight: Font.Weight) -> String {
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

        /// Inter, Exo 2, Dorost and Vazirmatn come with the app. Without Inter, the system's font is used.
        static let hasFonts: Bool = {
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
                NSFont(name: interName($0), size: 12) != nil
            }
        }()
    }

    /// A symbol, or text with a size of its own.
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        if isTerminal { return Typeface.mono(size).weight(weight) }
        return Font(Typeface.text(size, weight) as CTFont)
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
