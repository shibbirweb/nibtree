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
    public static let reopenTabsOnStart = SettingKey("reopenTabsOnStart", true)
    /// Recent Files keeps a list for each workspace.
    public static let recentFiles = SettingKey("recentFiles", true)
    /// The core reads it at the start too.
    public static let reopenWindows = SettingKey("reopenWindows", true)
    /// 0 is no limit, 1 a single tab.
    public static let tabLimit = SettingKey("tabLimit", 0, read: SettingValues.tabLimit)
    public static let unloadHiddenTabs = SettingKey("unloadHiddenTabs", true)
    public static let unloadHiddenTabsMinutes = SettingKey("unloadHiddenTabsMinutes", 15, of: [5, 15, 30, 60])
    public static let splitEditor = SettingKey("splitEditor", true)
    public static let wrapTabs = SettingKey("wrapTabs", false)
    public static let singleTabTitle = SettingKey("singleTabTitle", true)
    public static let autoSave = SettingKey<AutoSaveMode>("autoSave", .off)
    public static let autoSaveDelayMs = SettingKey("autoSaveDelayMs", 1000, in: 100...60_000)
    /// Unsaved text is kept over a restart, without asking.
    public static let rememberUnsaved = SettingKey("rememberUnsaved", true)
    public static let trimTrailingWhitespace = SettingKey("trimTrailingWhitespace", false)
    public static let insertFinalNewline = SettingKey("insertFinalNewline", false)
    public static let trimFinalNewlines = SettingKey("trimFinalNewlines", false)
    public static let markdownViewMode = SettingKey<MarkdownViewMode>("markdownViewMode", .split)
    /// Ask before a drag moves files.
    public static let confirmDragAndDrop = SettingKey("confirmDragAndDrop", true)
    public static let localHistoryEnabled = SettingKey("localHistoryEnabled", true)
    public static let localHistoryDays = SettingKey("localHistoryDays", 7, in: 1...90)
    public static let localHistorySizeMb = SettingKey("localHistorySizeMb", 200, in: 10...2000)

    static let filesKeys: [any SettingEntry] = [
        reopenTabsOnStart, recentFiles, reopenWindows, tabLimit, unloadHiddenTabs, unloadHiddenTabsMinutes,
        splitEditor, wrapTabs, singleTabTitle, autoSave, autoSaveDelayMs, rememberUnsaved, trimTrailingWhitespace,
        insertFinalNewline, trimFinalNewlines, markdownViewMode, confirmDragAndDrop, localHistoryEnabled,
        localHistoryDays, localHistorySizeMb,
    ]
}
