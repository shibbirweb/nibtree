public enum TerminalFontWeight: String, SettingWord {
    case normal, medium, bold
}

public enum TerminalCursorStyle: String, SettingWord {
    case block, bar, underline
}

/// Settings > Terminal.
extension Preferences {
    /// The path of the shell; nil is the login shell.
    public static let terminalShell = PreferenceKey<String?>(
        name: "terminalShell", fallback: nil, read: { .some(SettingValues.shell($0)) },
        write: { $0.map(JSONValue.string) ?? .null })
    /// A CSS `font-family` list; empty is the editor's font.
    public static let terminalFontFamily = PreferenceKey("terminalFontFamily", "", read: FontFamilies.terminal)
    public static let terminalFontSize = PreferenceKey<Double>("terminalFontSize", 13, in: 9...24)
    public static let terminalLineHeight = PreferenceKey<Double>("terminalLineHeight", 1.2, in: 1...2, step: 0.1)
    public static let terminalLetterSpacing = PreferenceKey("terminalLetterSpacing", 0, in: 0...5)
    public static let terminalFontWeight = PreferenceKey<TerminalFontWeight>("terminalFontWeight", .normal)
    public static let terminalFontWeightBold = PreferenceKey<TerminalFontWeight>("terminalFontWeightBold", .bold)
    public static let terminalLigatures = PreferenceKey("terminalLigatures", false)
    /// Symbol fonts stand in for what the terminal's font lacks.
    public static let terminalNerdFontIcons = PreferenceKey("terminalNerdFontIcons", true)
    public static let terminalCursorStyle = PreferenceKey<TerminalCursorStyle>("terminalCursorStyle", .block)
    public static let terminalCursorBlink = PreferenceKey("terminalCursorBlink", true)
    /// Lines kept above the screen.
    public static let terminalScrollback = PreferenceKey("terminalScrollback", 5000, in: 1000...100_000)
    public static let terminalCopyOnSelect = PreferenceKey("terminalCopyOnSelect", false)
    public static let terminalFind = PreferenceKey("terminalFind", true)
    public static let terminalFileLinks = PreferenceKey("terminalFileLinks", true)
    public static let terminalGpuAcceleration = PreferenceKey("terminalGpuAcceleration", true)
    public static let terminalUnicode11 = PreferenceKey("terminalUnicode11", true)
    public static let terminalOptionAsMeta = PreferenceKey("terminalOptionAsMeta", false)
    public static let terminalVisualBell = PreferenceKey("terminalVisualBell", true)
    public static let terminalSmoothScrolling = PreferenceKey("terminalSmoothScrolling", false)
    /// A file dropped on a terminal types its path.
    public static let terminalDropPaths = PreferenceKey("terminalDropPaths", true)

    static let terminalKeys: [any PreferenceEntry] = [
        terminalShell, terminalFontFamily, terminalFontSize, terminalLineHeight, terminalLetterSpacing,
        terminalFontWeight, terminalFontWeightBold, terminalLigatures, terminalNerdFontIcons, terminalCursorStyle,
        terminalCursorBlink, terminalScrollback, terminalCopyOnSelect, terminalFind, terminalFileLinks,
        terminalGpuAcceleration, terminalUnicode11, terminalOptionAsMeta, terminalVisualBell, terminalSmoothScrolling,
        terminalDropPaths,
    ]
}
