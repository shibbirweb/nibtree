/// Where three panes side by side meet, as shares of their width.
public struct ThreeSplit: Equatable, Sendable {
    public var first: Double
    public var second: Double

    public static let even = ThreeSplit(first: 1.0 / 3, second: 2.0 / 3)
    static let smallestPane = 0.15

    public init(first: Double, second: Double) {
        self.first = first
        self.second = second
    }

    /// Two numbers that leave every pane its smallest share, else the even split.
    init(reading json: JSONValue?) {
        self = .even
        // A saved value may be off by a rounding error.
        let least = Self.smallestPane - 1e-9
        guard let items = json?.items, items.count == 2, let first = items[0].number, let second = items[1].number,
            first >= least, second - first >= least, 1 - second >= least
        else {
            return
        }
        self.first = first
        self.second = second
    }
}

/// What `state.json` holds: recent folders, the session and the window's layout (`UiState` in
/// `src/lib/stores/settingsData.ts`).
public struct WindowState: Equatable, Sendable {
    static let mostRecent = 12
    static let mostRecentCommands = 20
    static let mostNodeVersions = 200

    public var recentFolders: [String]
    /// Each a list of folders.
    public var recentWorkspaces: [[String]]
    /// The folders open when the app closed, and its workspace file, which comes first.
    public var lastSession: [String]
    public var lastSessionFile: String?
    /// The file told of a session, even an empty one. Not written: `lastSession` says it.
    public var isSessionRecorded: Bool
    public var recentWorkspaceFiles: [String]
    /// For What's New after an update.
    public var lastRunVersion: String?
    /// A release that is not announced again.
    public var skippedVersion: String?
    /// The active repository by the folder it is in.
    public var activeRepositories: [String: String]
    /// Auto: the active repository follows the open tab. The current app reads it but never writes it, so it forgets a
    /// change at its next start. Here it is written, for this window.
    public var followsOpenTab: Bool
    /// The Node version for the scripts of each `package.json`: a folder, or "default".
    public var scriptNodeVersions: [String: String]

    /// The right side is open; `rightPanel` is kept while it is not.
    public var isRightOpen: Bool
    public var rightPanel: SidePanel
    public var leftPanel: SidePanel?
    public var isLeftBarVisible: Bool
    public var isRightBarVisible: Bool
    /// Where each icon of the bars is. All windows share it; what is open belongs to each.
    public var activityLayout: ActivityLayout
    public var leftWidth: Double
    public var rightWidth: Double
    public var diffSplitRatio: Double
    public var threePaneSplit: ThreeSplit
    /// The height of a stacked merge's top row, 0 for half of it, and the split of the row.
    public var mergeStackHeight: Double
    public var mergeStackRatio: Double
    /// The room for a commit's message above its files.
    public var commitInfoHeight: Double
    public var terminalHeight: Double
    public var terminalListWidth: Double
    public var changesListWidth: Double
    public var isChangesListVisible: Bool
    /// The Markdown preview's share beside the source.
    public var markdownPreviewRatio: Double
    /// The last one first.
    public var recentCommands: [String]

    /// The tabs of each workspace.
    var openTabs: OpenTabs
    /// The files of each workspace that were shown last.
    var recentFiles: RecentFileLists

    /// As they were read, for the part of the plan that checks and changes them: `commitMessages` (29).
    public var later: [String: JSONValue]
    var unknown: [String: JSONValue]

    public init() {
        self.init(reading: nil)
    }
}

extension WindowState {
    static let laterKeys: Set<String> = ["commitMessages"]
    /// Every key of `state.json` this version knows.
    static let keys: Set<String> = laterKeys.union([
        "recentWorkspaces", "lastSession", "lastSessionFile", "recentWorkspaceFiles", "lastRunVersion",
        "skippedVersion", "recentFolders", "recentRepos", "activeRepos", "activeRepoAuto", "scriptNodeVersions",
        "explorerOpen", "rightPanel", "leftBarVisible", "rightBarVisible", "activityLayout", "diffSplitRatio",
        "threePaneSplit", "mergeStackHeight", "mergeStackRatio", "leftPanel", "sidebarWidth", "explorerWidth",
        "commitInfoHeight", "terminalHeight", "terminalListWidth", "changesListWidth", "changesListVisible",
        "markdownPreviewRatio", "recentCommands", "openTabs", "recentFileLists",
    ])
    /// The keys each window keeps for itself: another window that changes them does not move this one's layout. The
    /// core alone writes `windows`.
    static let ownKeys: Set<String> = [
        "activeRepoAuto", "lastSession", "lastSessionFile", "explorerOpen", "rightPanel", "leftBarVisible",
        "rightBarVisible", "diffSplitRatio", "threePaneSplit", "mergeStackHeight", "mergeStackRatio", "leftPanel",
        "sidebarWidth", "explorerWidth", "commitInfoHeight", "terminalHeight", "terminalListWidth",
        "markdownPreviewRatio", "windows",
    ]
}
