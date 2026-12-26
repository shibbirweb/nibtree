/// The color themes by id, as `ui/web/src/lib/themes/themeIndex.ts` knows them: the kit has no colors, it only checks
/// which ids a setting may hold. A test keeps the lists equal to the current app's.
public enum ColorTheme {
    public static let usualLight = "gm-light"
    public static let usualDark = "gm-dark"

    /// Every theme for light or for dark, the high contrast ones last.
    static func ids(dark: Bool) -> [String] {
        dark ? darkIds + darkHighContrastIds : lightIds + lightHighContrastIds
    }

    /// A saved id, or the usual theme when there is no such one or it is of the other mode.
    public static func pick(_ themeId: String?, dark: Bool) -> String {
        guard let themeId, ids(dark: dark).contains(themeId) else {
            return dark ? usualDark : usualLight
        }
        return themeId
    }

    public static func isHighContrast(_ themeId: String) -> Bool {
        lightHighContrastIds.contains(themeId) || darkHighContrastIds.contains(themeId)
    }

    /// Whether dark is in use: the setting, or what macOS says for `system`.
    public static func isDark(_ theme: ThemeSetting, systemIsDark: Bool) -> Bool {
        switch theme {
        case .system: systemIsDark
        case .light: false
        case .dark: true
        }
    }

    private static let lightIds = [
        "gm-light", "github-light", "one-light", "solarized-light", "quiet-light", "ayu-light", "catppuccin-latte",
        "gruvbox-light", "tokyo-night-day", "rose-pine-dawn", "classic-light", "islet-light", "light-plus",
    ]
    private static let darkIds = [
        "gm-dark", "dusk", "islet-dark", "dark-plus", "one-dark-pro", "dracula", "monokai", "monokai-pro",
        "monokai-charcoal", "nord", "solarized-dark", "github-dark", "github-dark-dimmed", "gruvbox-dark",
        "tokyo-night", "catppuccin-mocha", "catppuccin-macchiato", "ayu-dark", "ayu-mirage", "material-palenight",
        "night-owl", "cobalt2", "rose-pine", "kanagawa",
    ]
    private static let lightHighContrastIds = [
        "high-contrast-light", "github-light-high-contrast",
    ]
    private static let darkHighContrastIds = [
        "high-contrast-dark", "github-dark-high-contrast", "amber-high-contrast",
    ]
}
