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
    public static let editorFontSizes = 10.0...20.0
    public static let editorFontSize = SettingKey<Double>("editorFontSize", 13, in: editorFontSizes)
    /// A multiple of the font's size.
    public static let editorLineHeight = SettingKey<Double>("editorLineHeight", 1.25, in: 1...2.5, step: 0.05)
    /// A CSS `font-family` list. Hashes and paths use it too.
    public static let editorFontFamily = SettingKey(
        "editorFontFamily", FontFamilies.usual, read: FontFamilies.editor)
    /// A CSS weight, 100 to 900.
    public static let editorFontWeight = SettingKey<Double>("editorFontWeight", 400, in: 100...900, step: 100)
    public static let fontLigatures = SettingKey("fontLigatures", false)
    public static let syntaxHighlighting = SettingKey("syntaxHighlighting", true)
    public static let tabSize = SettingKey("tabSize", 4, of: [2, 4, 8])
    /// Indent as the file does already.
    public static let detectIndentation = SettingKey("detectIndentation", true)
    public static let wordWrap = SettingKey("wordWrap", false)
    public static let renderWhitespace = SettingKey<RenderWhitespace>("renderWhitespace", .selection)
    public static let editorCursorStyle = SettingKey<EditorCursorStyle>("editorCursorStyle", .line)
    /// The width of the cursor `line`.
    public static let editorCursorWidth = SettingKey("editorCursorWidth", 2, in: 1...6)
    public static let editorCursorBlinking = SettingKey<EditorCursorBlinking>("editorCursorBlinking", .blink)
    /// The cursor glides to its new place.
    public static let editorCursorSmoothCaret = SettingKey("editorCursorSmoothCaret", false)
    /// How far the cursor reaches above and below the text.
    public static let editorCaretExtraTop = SettingKey("editorCaretExtraTop", 0, in: 0...10)
    public static let editorCaretExtraBottom = SettingKey("editorCaretExtraBottom", 0, in: 0...10)
    public static let editorAutoCloseBrackets = SettingKey("editorAutoCloseBrackets", true)
    public static let editorCompletion = SettingKey("editorCompletion", true)
    public static let editorCompletionOnTyping = SettingKey("editorCompletionOnTyping", true)
    public static let editorFoldGutter = SettingKey("editorFoldGutter", true)
    public static let editorIndentGuides = SettingKey("editorIndentGuides", true)
    public static let editorHighlightWord = SettingKey("editorHighlightWord", true)
    public static let editorScrollPastEnd = SettingKey("editorScrollPastEnd", true)
    public static let editorColumnSelection = SettingKey("editorColumnSelection", true)
    public static let editorStickyScroll = SettingKey("editorStickyScroll", true)
    public static let editorMinimap = SettingKey("editorMinimap", false)
    public static let editorBracketPairColors = SettingKey("editorBracketPairColors", true)
    public static let editorMatchBrackets = SettingKey("editorMatchBrackets", true)
    /// The column of the right margin line; 0 hides it.
    public static let editorRulerColumn = SettingKey("editorRulerColumn", 0, read: SettingValues.rulerColumn)
    /// The mouse wheel with Command changes the font's size.
    public static let mouseWheelZoom = SettingKey("mouseWheelZoom", false)

    static let editorKeys: [any SettingEntry] = [
        editorFontSize, editorLineHeight, editorFontFamily, editorFontWeight, fontLigatures, syntaxHighlighting,
        tabSize, detectIndentation, wordWrap, renderWhitespace, editorCursorStyle, editorCursorWidth,
        editorCursorBlinking, editorCursorSmoothCaret, editorCaretExtraTop, editorCaretExtraBottom,
        editorAutoCloseBrackets, editorCompletion, editorCompletionOnTyping, editorFoldGutter, editorIndentGuides,
        editorHighlightWord, editorScrollPastEnd, editorColumnSelection, editorStickyScroll, editorMinimap,
        editorBracketPairColors, editorMatchBrackets, editorRulerColumn, mouseWheelZoom,
    ]
}
