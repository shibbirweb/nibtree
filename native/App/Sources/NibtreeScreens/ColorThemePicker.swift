import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The color themes for light or for dark, by kind, with a swatch for each
/// (`src/lib/views/settings/ColorThemePicker.svelte`). A pick applies at once, also with the arrow keys.
struct ColorThemePicker: View {
    let isDark: Bool
    /// This mode is the one in use right now.
    let isInUse: Bool
    @Binding var selected: String
    /// They go with the view.
    @State private var swatches: [String: NThemeSwatchColors] = [:]

    var body: some View {
        let title = isDark ? "Dark theme" : "Light theme"
        let groups = Self.groups(isDark: isDark)
        NStack(gap: .sm) {
            NStack(direction: .row, gap: .md, align: .center) {
                NText(title, weight: .medium)
                if isInUse {
                    NPill("In use", tone: .accent)
                }
            }
            NOptionList(
                groups: groups, optionKey: { $0.id }, value: picked, label: title,
                option: { theme in
                    if let colors = swatches[theme.id] {
                        NThemeSwatch(colors: colors, label: theme.name)
                    }
                    NText(theme.name, truncate: true)
                })
        }
        .onAppear {
            for theme in groups.flatMap(\.options) {
                swatches[theme.id] = NThemeSwatchColors(themeId: theme.id)
            }
        }
    }

    private var picked: Binding<String?> {
        let selected = $selected
        return Binding {
            selected.wrappedValue
        } set: { themeId in
            if let themeId, themeId != selected.wrappedValue {
                selected.wrappedValue = themeId
            }
        }
    }

    /// The regular themes of the mode, then its high contrast ones (`themeGroups` in ui/web's `themeIndex.ts`).
    static func groups(isDark: Bool) -> [NOptionGroup<GMThemeInfo>] {
        let (kind, name) = isDark ? ("dark", "Dark") : ("light", "Light")
        return [
            NOptionGroup(label: name, options: GMTheme.all.filter { $0.kind == kind }),
            NOptionGroup(
                label: "High contrast", options: GMTheme.all.filter { $0.kind == "high-contrast-\(kind)" }),
        ]
    }
}
