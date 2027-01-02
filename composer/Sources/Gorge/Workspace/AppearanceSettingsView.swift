import SwiftUI

/// Theme, fonts and size, in cards of rows.
struct AppearanceSettingsView: View {
    @Bindable private var theme = Theme.Choice.shared
    /// Every font on the Mac, and those that have Persian letters.
    @State private var english: [String] = []
    @State private var persian: [String] = []

    @MainActor static func restoreDefaults() {
        let theme = Theme.Choice.shared
        theme.style = .standard
        theme.look = .dark
        theme.englishFont = Theme.Typeface.inter
        theme.persianFont = Theme.Typeface.dorost
        Zoom.shared.reset()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                heading("Theme")
                card {
                    row("Workspace theme", note: "Terminal draws the workspace in a monospaced font.") {
                        menu("Workspace theme", $theme.style, Theme.Style.allCases) { $0 == .foobar ? "foobar" : $0.rawValue.capitalized }
                    }
                    Hairline(.horizontal)
                    row("Look", note: "Light, dark, or as the Mac is.") {
                        menu("Look", $theme.look, Theme.Look.allCases) { $0.rawValue.capitalized }
                    }
                }
                heading("Fonts")
                card {
                    row("English font", note: theme.style == .terminal
                        ? "The Terminal theme always uses JetBrains Mono."
                        : theme.style == .foobar ? "The foobar theme always uses Exo 2." : "For menus, chats and the message box.") {
                        menu("English font", $theme.englishFont,
                             choices([Theme.Typeface.inter, Theme.Typeface.system], english, theme.englishFont)) { $0 }
                    }
                    Hairline(.horizontal)
                    row("Persian font", note: "Dorost underlines likely writing mistakes. Vazirmatn does not, and is used for Dorost's bold text.") {
                        menu("Persian font", $theme.persianFont,
                             choices([Theme.Typeface.dorost, Theme.Typeface.vazirmatn, Theme.Typeface.system], persian, theme.persianFont)) {
                            $0 == Theme.Typeface.dorost ? "Dorost" : $0
                        }
                    }
                    Hairline(.horizontal)
                    DirectedText(text: "نمونهٔ متن فارسی با چند واژهٔ English و عدد ۱۲۳. می خواهم آن را بخوانم.",
                                 font: Theme.Typeface.message)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Theme.Space.md)
                }
                heading("Size")
                card {
                    row("Zoom", note: "Also ⌘+, ⌘− and ⌘0.") {
                        HStack(spacing: Theme.Space.xs) {
                            stepper("minus", "Zoom out", Zoom.shared.canZoomOut) { Zoom.shared.zoomOut() }
                            Text("\(Zoom.shared.percent)%").font(Theme.Typeface.controlMedium).monospacedDigit()
                                .foregroundStyle(Theme.Palette.textPrimary).frame(minWidth: 44.zoomed)
                            stepper("plus", "Zoom in", Zoom.shared.canZoomIn) { Zoom.shared.zoomIn() }
                        }
                    }
                }
            }
            .frame(maxWidth: 620.zoomed)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Theme.Space.xl)
            .padding(.vertical, Theme.Space.lg)
        }
        .onAppear {
            let manager = NSFontManager.shared
            // Names with a dot in front are the system's own.
            let families = manager.availableFontFamilies.filter { !$0.hasPrefix(".") }
            let own = [Theme.Typeface.inter, Theme.Typeface.dorost, Theme.Typeface.vazirmatn]
            english = families.filter { !own.contains($0) }
            persian = families.filter {
                !own.contains($0) && NSFont(descriptor: NSFontDescriptor(fontAttributes: [.family: $0]), size: 12)?
                    .coveredCharacterSet.contains("پ") == true
            }
        }
    }

    /// The app's own fonts first. A chosen one that is gone stays in the menu.
    private func choices(_ own: [String], _ installed: [String], _ chosen: String) -> [String] {
        let all = own + installed
        return all.contains(chosen) ? all : all + [chosen]
    }

    private func menu<Value: Hashable>(_ label: String, _ selection: Binding<Value>, _ values: [Value],
                                       name: @escaping (Value) -> String) -> some View {
        Picker(label, selection: selection) {
            ForEach(values, id: \.self) { Text(name($0)).tag($0) }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .frame(width: 200.zoomed, alignment: .trailing)
    }

    private func stepper(_ icon: String, _ label: String, _ enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icon).frame(width: 12.zoomed) }
            .buttonStyle(AccountButtonStyle(agent: .fallback, secondary: true, height: 26))
            .disabled(!enabled)
            .accessibilityLabel(label)
    }

    private func heading(_ title: String) -> some View {
        Text(title).font(Theme.Typeface.heading).foregroundStyle(Theme.Palette.textPrimary)
            .padding(.top, Theme.Space.xs)
            .accessibilityAddTraits(.isHeader)
    }

    private func card(@ViewBuilder content: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.corner(10), style: .continuous)
        return VStack(spacing: 0, content: content)
            .background(Theme.Palette.elevated, in: shape)
            .overlay(shape.strokeBorder(Theme.Palette.border))
    }

    private func row(_ title: String, note: String, @ViewBuilder control: () -> some View) -> some View {
        HStack(spacing: Theme.Space.md) {
            VStack(alignment: .leading, spacing: 2.zoomed) {
                Text(title).font(Theme.Typeface.controlSemibold).foregroundStyle(Theme.Palette.textPrimary)
                Text(note).font(Theme.Typeface.secondary).foregroundStyle(Theme.Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            control()
        }
        .padding(Theme.Space.md)
    }
}
