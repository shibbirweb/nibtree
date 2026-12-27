/// The file editor, a side of a diff, or a pane of the merge tool.
public enum EditorKind: CaseIterable, Sendable {
    case file, diff, merge
}

/// What an editor may have beside its text, each switched by a setting (`src/lib/editor/featurePlan.ts`).
public enum EditorFeature: CaseIterable, Sendable {
    case autoCloseBrackets, completion, foldGutter, indentGuides, highlightWord, scrollPastEnd, columnSelection
    case ruler, stickyScroll, minimap, bracketPairColors, matchBrackets

    /// Typing aids help only where you type code. Folding and scrolling past the end would move one pane's lines
    /// against the others. The sides of a diff share one scroller, so sticky scroll and the minimap are the file
    /// editor's only. Drawing and selecting work everywhere.
    public var kinds: Set<EditorKind> {
        switch self {
        case .autoCloseBrackets, .completion, .foldGutter, .scrollPastEnd, .stickyScroll, .minimap: [.file]
        case .indentGuides, .highlightWord, .columnSelection, .ruler, .bracketPairColors, .matchBrackets:
            [.file, .diff, .merge]
        }
    }
}

/// Which of them the settings turn on.
public struct EditorFeatures: Equatable, Sendable {
    /// Those that are on; the margin line with a column only.
    public let on: Set<EditorFeature>
    /// 0 hides the margin line.
    public let rulerColumn: Int
    public let completesOnTyping: Bool

    public init(_ preferences: Preferences) {
        let switches: [(EditorFeature, Bool)] = [
            (.autoCloseBrackets, preferences[Preferences.editorAutoCloseBrackets]),
            (.completion, preferences[Preferences.editorCompletion]),
            (.foldGutter, preferences[Preferences.editorFoldGutter]),
            (.indentGuides, preferences[Preferences.editorIndentGuides]),
            (.highlightWord, preferences[Preferences.editorHighlightWord]),
            (.scrollPastEnd, preferences[Preferences.editorScrollPastEnd]),
            (.columnSelection, preferences[Preferences.editorColumnSelection]),
            (.ruler, preferences[Preferences.editorRulerColumn] > 0),
            (.stickyScroll, preferences[Preferences.editorStickyScroll]),
            (.minimap, preferences[Preferences.editorMinimap]),
            (.bracketPairColors, preferences[Preferences.editorBracketPairColors]),
            (.matchBrackets, preferences[Preferences.editorMatchBrackets]),
        ]
        on = Set(switches.filter(\.1).map(\.0))
        rulerColumn = preferences[Preferences.editorRulerColumn]
        completesOnTyping = preferences[Preferences.editorCompletionOnTyping]
    }

    /// It is on and belongs in this kind of editor.
    public func applies(_ feature: EditorFeature, in kind: EditorKind) -> Bool {
        on.contains(feature) && feature.kinds.contains(kind)
    }
}
