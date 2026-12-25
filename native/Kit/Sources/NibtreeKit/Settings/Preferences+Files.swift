/// When a file saves itself.
public enum AutoSaveMode: String, SettingWord {
    case off, afterDelay, onFocusChange
}

/// How a Markdown file opens: its source, the source beside the page, or the page to write in.
public enum MarkdownViewMode: String, SettingWord {
    case editor, split, preview
}

/// Tabs, windows, saving, Markdown and Local History.
extension Preferences {
    public static let reopenTabsOnStart = PreferenceKey("reopenTabsOnStart", true)
    /// Recent Files keeps a list for each workspace.
    public static let recentFiles = PreferenceKey("recentFiles", true)
    /// The core reads it at the start too.
    public static let reopenWindows = PreferenceKey("reopenWindows", true)
    /// 0 is no limit, 1 a single tab.
    public static let tabLimit = PreferenceKey("tabLimit", 0, read: SettingValues.tabLimit)
    public static let unloadHiddenTabs = PreferenceKey("unloadHiddenTabs", true)
    public static let unloadHiddenTabsMinutes = PreferenceKey("unloadHiddenTabsMinutes", 15, of: [5, 15, 30, 60])
    public static let splitEditor = PreferenceKey("splitEditor", true)
    public static let wrapTabs = PreferenceKey("wrapTabs", false)
    public static let singleTabTitle = PreferenceKey("singleTabTitle", true)
    public static let autoSave = PreferenceKey<AutoSaveMode>("autoSave", .off)
    public static let autoSaveDelayMs = PreferenceKey("autoSaveDelayMs", 1000, in: 100...60_000)
    /// Unsaved text is kept over a restart, without asking.
    public static let rememberUnsaved = PreferenceKey("rememberUnsaved", true)
    public static let trimTrailingWhitespace = PreferenceKey("trimTrailingWhitespace", false)
    public static let insertFinalNewline = PreferenceKey("insertFinalNewline", false)
    public static let trimFinalNewlines = PreferenceKey("trimFinalNewlines", false)
    public static let markdownViewMode = PreferenceKey<MarkdownViewMode>("markdownViewMode", .split)
    /// Ask before a drag moves files.
    public static let confirmDragAndDrop = PreferenceKey("confirmDragAndDrop", true)
    public static let localHistoryEnabled = PreferenceKey("localHistoryEnabled", true)
    public static let localHistoryDays = PreferenceKey("localHistoryDays", 7, in: 1...90)
    public static let localHistorySizeMb = PreferenceKey("localHistorySizeMb", 200, in: 10...2000)

    static let filesKeys: [any PreferenceEntry] = [
        reopenTabsOnStart, recentFiles, reopenWindows, tabLimit, unloadHiddenTabs, unloadHiddenTabsMinutes,
        splitEditor, wrapTabs, singleTabTitle, autoSave, autoSaveDelayMs, rememberUnsaved, trimTrailingWhitespace,
        insertFinalNewline, trimFinalNewlines, markdownViewMode, confirmDragAndDrop, localHistoryEnabled,
        localHistoryDays, localHistorySizeMb,
    ]
}
