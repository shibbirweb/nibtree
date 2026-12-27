import CoreGraphics
import NibtreeKit
import NibtreeUI

/// What the settings change for all windows at once: the fonts and the file icons, which the whole program has once.
@MainActor
public enum SharedLook {
    public static func use(_ preferences: Preferences) {
        NTypography.use(
            codeFont: preferences[Preferences.editorFontFamily],
            uiSize: CGFloat(preferences[Preferences.uiFontSize]),
            code: NCodeFont(
                size: CGFloat(preferences[Preferences.editorFontSize]),
                weight: Int(preferences[Preferences.editorFontWeight]),
                lineHeight: preferences[Preferences.editorLineHeight],
                ligatures: preferences[Preferences.fontLigatures]))
        FileIcons.store.use(preferences[Preferences.fileIcons])
    }
}
