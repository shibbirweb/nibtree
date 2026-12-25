/// Two columns that scroll on their own, two that scroll as one, or one.
public enum DiffLayout: String, SettingWord {
    case sideBySide, aligned, inline
}

/// How many columns a diff has where there is a third version.
public enum DiffPanes: String, SettingWord {
    case two, three
}

/// The merge tool's three panes side by side, or the result below the two sides.
public enum MergeLayout: String, SettingWord {
    case columns, stacked
}

public enum CommitBoxLayout: String, SettingWord {
    case single, perRepo
}

/// How Update Project pulls.
public enum UpdateMethod: String, SettingWord {
    case merge, rebase
}

/// `default` leaves it to git's `commit.gpgSign`.
public enum CommitGpgSign: String, SettingWord {
    case `default`, sign, noSign
}

/// Settings > Git: blame, diffs, merges, fetching and commits.
extension Preferences {
    public static let currentLineBlame = PreferenceKey("currentLineBlame", true)
    public static let blameGutter = PreferenceKey("blameGutter", false)
    public static let ignoreWhitespace = PreferenceKey("ignoreWhitespace", false)
    public static let diffLayout = PreferenceKey<DiffLayout>("diffLayout", .sideBySide)
    public static let changesDiffPanes = PreferenceKey<DiffPanes>("changesDiffPanes", .two)
    /// For a merge commit's file that both sides changed.
    public static let mergeDiffPanes = PreferenceKey<DiffPanes>("mergeDiffPanes", .three)
    public static let mergeLayout = PreferenceKey<MergeLayout>("mergeLayout", .columns)
    /// The log shows every branch.
    public static let logAllRefs = PreferenceKey("logAllRefs", true)
    public static let autoFetch = PreferenceKey("autoFetch", true)
    public static let autoFetchIntervalMinutes = PreferenceKey("autoFetchIntervalMinutes", 10, in: 1...1440)
    public static let updateMethod = PreferenceKey<UpdateMethod>("updateMethod", .merge)
    public static let commitSignOff = PreferenceKey("commitSignOff", false)
    public static let commitGpgSign = PreferenceKey<CommitGpgSign>("commitGpgSign", .default)
    public static let commitMessageHistory = PreferenceKey("commitMessageHistory", true)
    /// A warning under a subject longer than 72 characters.
    public static let commitSubjectGuide = PreferenceKey("commitSubjectGuide", true)
    public static let commitBoxLayout = PreferenceKey<CommitBoxLayout>("commitBoxLayout", .single)
    /// Checked in part 29.
    public static let commitTemplates = PreferenceKey("commitTemplates", unchecked: .array([]))
    public static let gitConsole = PreferenceKey("gitConsole", false)

    static let gitKeys: [any PreferenceEntry] = [
        currentLineBlame, blameGutter, ignoreWhitespace, diffLayout, changesDiffPanes, mergeDiffPanes, mergeLayout,
        logAllRefs, autoFetch, autoFetchIntervalMinutes, updateMethod, commitSignOff, commitGpgSign,
        commitMessageHistory, commitSubjectGuide, commitBoxLayout, commitTemplates, gitConsole,
    ]
}
