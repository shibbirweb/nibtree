import NibtreeKit
import NibtreeUI
import SwiftUI

/// Welcome > Customize: the theme, the color theme, font sizes and rounded panels, without opening the settings
/// (`src/lib/views/welcome/WelcomeCustomize.svelte`). All settings comes with part 52: until then a click does nothing.
struct WelcomeCustomize: View {
    let settings: SettingsStore
    /// The window's own, so also what "System" is now.
    @Environment(\.colorScheme) private var colorScheme

    private static let themes: [NSegmentedOption<ThemeSetting>] = [
        NSegmentedOption(value: .system, label: "System"), NSegmentedOption(value: .light, label: "Light"),
        NSegmentedOption(value: .dark, label: "Dark"),
    ]

    var body: some View {
        let isDark = colorScheme == .dark
        WelcomePageFrame(page: .customize) {
            NStack(gap: .none) {
                NSettingRow(title: "Theme", plain: true) {
                    NSegmented(options: Self.themes, value: binding(Preferences.theme), label: "Theme")
                }
                // The picker names its mode itself (Light theme, Dark theme), so it needs no row title.
                NStack(paddingY: .lg) {
                    ColorThemePicker(
                        isDark: isDark, isInUse: true,
                        selected: binding(isDark ? Preferences.darkColorTheme : Preferences.lightColorTheme)
                    )
                    .id(isDark)
                }
                NSettingRow(title: "Interface font size", plain: true) {
                    fontSize(Preferences.uiFontSize, in: Preferences.uiFontSizes, label: "Interface font size")
                }
                NSettingRow(title: "Editor font size", plain: true) {
                    fontSize(Preferences.editorFontSize, in: Preferences.editorFontSizes, label: "Editor font size")
                }
                NSettingRow(title: "Rounded panels", plain: true, onToggle: { toggleRoundedPanels() }) {
                    NSwitch(checked: binding(Preferences.roundedPanels), label: "Rounded panels")
                }
            }
            NStack(direction: .row) {
                NLink("All settings...") {}
            }
        }
    }

    private func toggleRoundedPanels() {
        settings.set(Preferences.roundedPanels, to: !settings.preferences[Preferences.roundedPanels])
    }

    private func binding<Value: Sendable>(_ key: SettingKey<Value>) -> Binding<Value> {
        Binding { [settings] in
            settings.preferences[key]
        } set: { [settings] value in
            settings.set(key, to: value)
        }
    }

    /// It applies with every step, and is saved once at the end of the drag.
    private func fontSize(_ key: SettingKey<Double>, in range: ClosedRange<Double>, label: String) -> some View {
        let size: Binding<Double> = Binding { [settings] in
            settings.preferences[key]
        } set: { [settings] points in
            settings.adjust(key, to: points)
        }
        return NSlider(
            value: size, min: range.lowerBound, max: range.upperBound, step: 0.5, label: label,
            format: { "\(NSliderMath.text($0))px" }
        )
        .onCommit { settings.keepLayout() }
    }
}
