import CoreGraphics
import NibtreeKit
import NibtreeUI

/// What the settings change for all windows at once: the fonts and the file icons, which the whole program has once.
@MainActor
public enum SharedLook {
    public static func use(_ preferences: Preferences) {
        NTypography.use(
            codeFont: preferences[Preferences.editorFontFamily],
            uiSize: CGFloat(preferences[Preferences.uiFontSize]))
        FileIcons.store.use(preferences[Preferences.fileIcons])
    }
}
