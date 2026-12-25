public enum TerminalFontWeight: String, SettingWord {
    case normal, medium, bold
}

public enum TerminalCursorStyle: String, SettingWord {
    case block, bar, underline
}

/// Settings > Terminal.
extension Preferences {
    /// The path of the shell; nil is the login shell.
    public static let terminalShell = SettingKey<String?>(
        name: "terminalShell", fallback: nil, read: { .some(SettingValues.shell($0)) },
        write: { $0.map(JSONValue.string) ?? .null })
    /// A CSS `font-family` list; empty is the editor's font.
    public static let terminalFontFamily = SettingKey("terminalFontFamily", "", read: FontFamilies.terminal)
    public static let terminalFontSize = SettingKey<Double>("terminalFontSize", 13, in: 9...24)
    public static let terminalLineHeight = SettingKey<Double>("terminalLineHeight", 1.2, in: 1...2, step: 0.1)
    public static let terminalLetterSpacing = SettingKey("terminalLetterSpacing", 0, in: 0...5)
    public static let terminalFontWeight = SettingKey<TerminalFontWeight>("terminalFontWeight", .normal)
    public static let terminalFontWeightBold = SettingKey<TerminalFontWeight>("terminalFontWeightBold", .bold)
    public static let terminalLigatures = SettingKey("terminalLigatures", false)
    /// Symbol fonts stand in for what the terminal's font lacks.
    public static let terminalNerdFontIcons = SettingKey("terminalNerdFontIcons", true)
    public static let terminalCursorStyle = SettingKey<TerminalCursorStyle>("terminalCursorStyle", .block)
    public static let terminalCursorBlink = SettingKey("terminalCursorBlink", true)
    /// Lines kept above the screen.
    public static let terminalScrollback = SettingKey("terminalScrollback", 5000, in: 1000...100_000)
    public static let terminalCopyOnSelect = SettingKey("terminalCopyOnSelect", false)
    public static let terminalFind = SettingKey("terminalFind", true)
    public static let terminalFileLinks = SettingKey("terminalFileLinks", true)
    public static let terminalGpuAcceleration = SettingKey("terminalGpuAcceleration", true)
    public static let terminalUnicode11 = SettingKey("terminalUnicode11", true)
    public static let terminalOptionAsMeta = SettingKey("terminalOptionAsMeta", false)
    public static let terminalVisualBell = SettingKey("terminalVisualBell", true)
    public static let terminalSmoothScrolling = SettingKey("terminalSmoothScrolling", false)
    /// A file dropped on a terminal types its path.
    public static let terminalDropPaths = SettingKey("terminalDropPaths", true)

    static let terminalKeys: [any SettingEntry] = [
        terminalShell, terminalFontFamily, terminalFontSize, terminalLineHeight, terminalLetterSpacing,
        terminalFontWeight, terminalFontWeightBold, terminalLigatures, terminalNerdFontIcons, terminalCursorStyle,
        terminalCursorBlink, terminalScrollback, terminalCopyOnSelect, terminalFind, terminalFileLinks,
        terminalGpuAcceleration, terminalUnicode11, terminalOptionAsMeta, terminalVisualBell, terminalSmoothScrolling,
        terminalDropPaths,
    ]
}
