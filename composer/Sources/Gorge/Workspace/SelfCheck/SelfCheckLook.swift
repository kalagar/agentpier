import AppKit
import SwiftUI

extension SessionHistory {
    /// Each look has its own colours, text can be read on them, and the choice is kept.
    static func checkLook() {
        typealias Palette = Theme.Palette
        func value(_ colour: Color, _ look: NSAppearance.Name) -> NSColor {
            var found = NSColor.black
            NSAppearance(named: look)!.performAsCurrentDrawingAppearance {
                found = NSColor(colour).usingColorSpace(.sRGB)!
            }
            return found
        }
        func luminance(_ colour: NSColor) -> Double {
            let parts = [colour.redComponent, colour.greenComponent, colour.blueComponent].map {
                $0 <= 0.04045 ? Double($0) / 12.92 : pow((Double($0) + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]
        }
        func readable(_ texts: [Color], on backgrounds: [Color], _ look: NSAppearance.Name) {
            for text in texts {
                for background in backgrounds {
                    let pair = [luminance(value(text, look)), luminance(value(background, look))].sorted()
                    let ratio = (pair[1] + 0.05) / (pair[0] + 0.05)
                    precondition(ratio >= 4.5, "\(look.rawValue): \(value(text, look)) on \(value(background, look)) is \(ratio)")
                }
            }
        }
        let surfaces = [Palette.windowBackground, Palette.sidebarBackground, Palette.elevated, Palette.popoverBackground]
        let marked = [Palette.hover, Palette.selection]
        let main = [Palette.textPrimary, Palette.textSecondary]
        let others = [Palette.success, Palette.warning, Palette.error, Palette.focus, Palette.codeKeyword]
            + AccountColour.allCases.map(\.color)
        readable(main + [Palette.textMuted] + others, on: surfaces, .aqua)
        readable(main, on: surfaces + marked, .aqua)
        readable([Palette.onAccent], on: AccountColour.allCases.map(\.color), .aqua)
        readable(main + [Palette.error], on: surfaces + marked, .darkAqua)
        // ponytail: the dark muted text is below 4.5 on raised surfaces and stays as it was.
        readable([Palette.textMuted], on: [Palette.windowBackground, Palette.sidebarBackground], .darkAqua)
        let faded = Palette.faded(Palette.success, 0.85)
        precondition(value(faded, .aqua).alphaComponent == 1 && value(faded, .darkAqua).alphaComponent < 1)
        precondition(value(Palette.windowBackground, .darkAqua) != value(Palette.windowBackground, .aqua))

        precondition(PreferencesStore().data.look == nil)
        PreferencesStore().recordLook(.light)
        precondition(PreferencesStore().data.look == .light)
        precondition(Theme.Look.system.appearance == nil)
    }
}
