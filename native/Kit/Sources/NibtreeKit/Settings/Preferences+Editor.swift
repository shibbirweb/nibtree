/// Which spaces and tabs are drawn.
public enum RenderWhitespace: String, SettingWord {
    case none, boundary, selection, trailing, all
}

public enum EditorCursorStyle: String, SettingWord {
    case line, block, underline
    case thinLine = "line-thin"
    case blockOutline = "block-outline"
    case thinUnderline = "underline-thin"
}

public enum EditorCursorBlinking: String, SettingWord {
    case blink, smooth, phase, expand, solid
}

/// Settings > Editor: how code looks and what typing does.
extension Preferences {
    public static let editorFontSize = PreferenceKey<Double>("editorFontSize", 13, in: 10...20)
    /// A multiple of the font's size.
    public static let editorLineHeight = PreferenceKey<Double>("editorLineHeight", 1.25, in: 1...2.5, step: 0.05)
    /// A CSS `font-family` list. Hashes and paths use it too.
    public static let editorFontFamily = PreferenceKey(
        "editorFontFamily", FontFamilies.usual, read: FontFamilies.editor)
    /// A CSS weight, 100 to 900.
    public static let editorFontWeight = PreferenceKey<Double>("editorFontWeight", 400, in: 100...900, step: 100)
    public static let fontLigatures = PreferenceKey("fontLigatures", false)
    public static let syntaxHighlighting = PreferenceKey("syntaxHighlighting", true)
    public static let tabSize = PreferenceKey("tabSize", 4, of: [2, 4, 8])
    /// Indent as the file does already.
    public static let detectIndentation = PreferenceKey("detectIndentation", true)
    public static let wordWrap = PreferenceKey("wordWrap", false)
    public static let renderWhitespace = PreferenceKey<RenderWhitespace>("renderWhitespace", .selection)
    public static let editorCursorStyle = PreferenceKey<EditorCursorStyle>("editorCursorStyle", .line)
    /// The width of the cursor `line`.
    public static let editorCursorWidth = PreferenceKey("editorCursorWidth", 2, in: 1...6)
    public static let editorCursorBlinking = PreferenceKey<EditorCursorBlinking>("editorCursorBlinking", .blink)
    /// The cursor glides to its new place.
    public static let editorCursorSmoothCaret = PreferenceKey("editorCursorSmoothCaret", false)
    /// How far the cursor reaches above and below the text.
    public static let editorCaretExtraTop = PreferenceKey("editorCaretExtraTop", 0, in: 0...10)
    public static let editorCaretExtraBottom = PreferenceKey("editorCaretExtraBottom", 0, in: 0...10)
    public static let editorAutoCloseBrackets = PreferenceKey("editorAutoCloseBrackets", true)
    public static let editorCompletion = PreferenceKey("editorCompletion", true)
    public static let editorCompletionOnTyping = PreferenceKey("editorCompletionOnTyping", true)
    public static let editorFoldGutter = PreferenceKey("editorFoldGutter", true)
    public static let editorIndentGuides = PreferenceKey("editorIndentGuides", true)
    public static let editorHighlightWord = PreferenceKey("editorHighlightWord", true)
    public static let editorScrollPastEnd = PreferenceKey("editorScrollPastEnd", true)
    public static let editorColumnSelection = PreferenceKey("editorColumnSelection", true)
    public static let editorStickyScroll = PreferenceKey("editorStickyScroll", true)
    public static let editorMinimap = PreferenceKey("editorMinimap", false)
    public static let editorBracketPairColors = PreferenceKey("editorBracketPairColors", true)
    public static let editorMatchBrackets = PreferenceKey("editorMatchBrackets", true)
    /// The column of the right margin line; 0 hides it.
    public static let editorRulerColumn = PreferenceKey("editorRulerColumn", 0, read: SettingValues.rulerColumn)
    /// The mouse wheel with Command changes the font's size.
    public static let mouseWheelZoom = PreferenceKey("mouseWheelZoom", false)

    static let editorKeys: [any PreferenceEntry] = [
        editorFontSize, editorLineHeight, editorFontFamily, editorFontWeight, fontLigatures, syntaxHighlighting,
        tabSize, detectIndentation, wordWrap, renderWhitespace, editorCursorStyle, editorCursorWidth,
        editorCursorBlinking, editorCursorSmoothCaret, editorCaretExtraTop, editorCaretExtraBottom,
        editorAutoCloseBrackets, editorCompletion, editorCompletionOnTyping, editorFoldGutter, editorIndentGuides,
        editorHighlightWord, editorScrollPastEnd, editorColumnSelection, editorStickyScroll, editorMinimap,
        editorBracketPairColors, editorMatchBrackets, editorRulerColumn, mouseWheelZoom,
    ]
}
