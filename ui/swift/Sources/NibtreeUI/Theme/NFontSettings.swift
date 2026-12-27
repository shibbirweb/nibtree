import NibtreeTokens
import SwiftUI

/// Tells the views on the screen that a font people set has changed (`NTypography.use`). A view that measures words
/// while it is made is made again, and a palette of another `version` is another one, so every canvas draws again.
@MainActor
@Observable
final class NFontSettings {
    static let shared = NFontSettings()

    private(set) var version = 0

    /// The view being made depends on the fonts from here on.
    func watch() {
        _ = version
    }

    func changed() {
        version += 1
    }
}

extension NTypography {
    /// The fonts of the app's settings, for every window: `codeFont` is a CSS `font-family` list for code, hashes and
    /// paths, and `uiSize` the size of the words that have none of their own, as ui/web's `--ui-size`. Nil is the
    /// tokens' own. `code` is how editors, diffs and merge panes set it. What is on the screen follows at once.
    @MainActor
    public static func use(codeFont list: String?, uiSize size: CGFloat? = nil, code: NCodeFont = NCodeFont()) {
        let names = list.map(families(in:)) ?? GMFontFamilyMono.names
        let size = size ?? GMFontSize.ui
        guard names != codeNames || size != uiSize || code != self.code else {
            return
        }
        replace(codeNames: names, uiSize: size, code: code)
        NTextMetrics.forget()
        NTextEngine.forget()
        NHighlightLook.forget()
        NSectionTitleLayout.forget()
        NCodePage.forget()
        NDiffPanes.forget()
        NMarkdownMetrics.forget()
        NMarkdownPage.forget()
        NTerminalMetrics.forget()
        NFontSampleLook.forget()
        NFontSettings.shared.changed()
    }

    /// The names of a CSS `font-family` list such as `"JetBrains Mono", monospace`.
    static func families(in list: String) -> [String] {
        list.split(separator: ",").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\"' ")) }
    }
}
