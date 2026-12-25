import Testing

@testable import NibtreeKit

/// The cases of `src/lib/themes/apply.test.ts` and `ui/web/src/lib/themes/themeIndex.test.ts`.
@Suite("Color themes")
struct ThemeTests {
    @Test("has the current app's themes, in its order")
    func index() throws {
        let themes = try #require(try CaseFile.settings.get().themes)
        #expect(ColorTheme.ids(dark: false) == (themes["light"] ?? []) + (themes["high-contrast-light"] ?? []))
        #expect(ColorTheme.ids(dark: true) == (themes["dark"] ?? []) + (themes["high-contrast-dark"] ?? []))
        for (kind, ids) in themes {
            #expect(ids.allSatisfy { ColorTheme.isHighContrast($0) == kind.hasPrefix("high-contrast") })
        }
        #expect(ColorTheme.ids(dark: false).first == ColorTheme.usualLight)
        #expect(ColorTheme.ids(dark: true).first == ColorTheme.usualDark)
    }

    @Test("keeps a theme of the right mode, else takes the usual one")
    func pick() {
        #expect(ColorTheme.pick("dracula", dark: true) == "dracula")
        #expect(ColorTheme.pick("high-contrast-light", dark: false) == "high-contrast-light")
        #expect(ColorTheme.pick("dracula", dark: false) == ColorTheme.usualLight)
        #expect(ColorTheme.pick("github-light", dark: true) == ColorTheme.usualDark)
        #expect(ColorTheme.pick("no-such-theme", dark: true) == ColorTheme.usualDark)
        #expect(ColorTheme.pick(nil, dark: false) == ColorTheme.usualLight)
    }

    @Test("follows macOS only for System")
    func mode() {
        #expect(ColorTheme.isDark(.system, systemIsDark: true))
        #expect(!ColorTheme.isDark(.system, systemIsDark: false))
        #expect(!ColorTheme.isDark(.light, systemIsDark: true))
        #expect(ColorTheme.isDark(.dark, systemIsDark: false))
    }
}
