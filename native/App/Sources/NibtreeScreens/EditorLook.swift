import NibtreeKit
import NibtreeUI
import SwiftUI

/// What the settings say about an editor, in the words of the library.
struct EditorLook: Equatable {
    let aids: NCodeAids
    let marks: NCodeMarks
    let cursor: NCodeCursor
    let selectsColumns: Bool

    init(_ preferences: Preferences, for kind: EditorKind) {
        let features = EditorFeatures(preferences)
        let has = { features.applies($0, in: kind) }
        aids = NCodeAids(
            closesBrackets: has(.autoCloseBrackets), matchesBrackets: has(.matchBrackets),
            indentsOnInput: kind != .diff, completes: has(.completion),
            completesOnTyping: features.completesOnTyping)
        var marks = NCodeMarks()
        marks.whitespace = NCodeWhitespace(rawValue: preferences[Preferences.renderWhitespace].rawValue) ?? .none
        marks.hasIndentGuides = has(.indentGuides)
        marks.colorsBrackets = has(.bracketPairColors)
        marks.rulerColumn = has(.ruler) ? features.rulerColumn : 0
        marks.matching = has(.highlightWord) ? .word : .selection
        marks.yieldsToSelection = true
        marks.scrollsPastEnd = has(.scrollPastEnd)
        marks.hasFoldArrows = has(.foldGutter)
        marks.hasStickyScroll = has(.stickyScroll)
        marks.hasMinimap = has(.minimap)
        marks.hasMarkStrip = kind == .file
        self.marks = marks
        selectsColumns = has(.columnSelection)
        cursor = Self.cursor(preferences)
    }

    private static func cursor(_ preferences: Preferences) -> NCodeCursor {
        var cursor = NCodeCursor()
        cursor.shape =
            switch preferences[Preferences.editorCursorStyle] {
            case .line: .line
            case .thinLine: .lineThin
            case .block: .block
            case .blockOutline: .blockOutline
            case .underline: .underline
            case .thinUnderline: .underlineThin
            }
        cursor.width = CGFloat(preferences[Preferences.editorCursorWidth])
        cursor.blinking =
            switch preferences[Preferences.editorCursorBlinking] {
            case .blink: .blink
            case .smooth: .smooth
            case .phase: .phase
            case .expand: .expand
            case .solid: .solid
            }
        cursor.glides = preferences[Preferences.editorCursorSmoothCaret]
        cursor.extraTop = CGFloat(preferences[Preferences.editorCaretExtraTop])
        cursor.extraBottom = CGFloat(preferences[Preferences.editorCaretExtraBottom])
        return cursor
    }

    @MainActor
    func apply(to pane: NCodePane) {
        pane.aids = aids
        pane.marks = marks
        pane.cursor = cursor
        pane.selectsColumns = selectsColumns
    }
}

/// The wheel over an editor changes the setting, for all editors. One for the program: it is one hand.
@MainActor
enum EditorZoom {
    private static var wheel = WheelZoom()

    static func listen(_ pane: NCodePane, isOn: Bool, _ settings: SettingsStore) {
        guard isOn else {
            pane.onzoom = nil
            return
        }
        pane.onzoom = { [weak settings] distance, isInLines in
            guard let settings else {
                return
            }
            let size = settings.preferences[Preferences.editorFontSize]
            let next = wheel.size(from: size, distance: distance, isInLines: isInLines)
            if next != size {
                settings.set(Preferences.editorFontSize, to: next)
            }
        }
    }
}
