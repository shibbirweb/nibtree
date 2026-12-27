/// What the menu bar's state is worked out from, for one window (`MenuInputs` in `src/lib/menu/menuState.ts`). A part
/// that brings a feature fills in its own; until then its values say that there is nothing.
public struct MenuInputs: Equatable, Sendable {
    /// What the editor area shows.
    public enum ShownView: String, Sendable {
        case diff, log, file, none
    }

    /// Which list the diff on screen belongs to, when lines of it can be staged.
    public enum DiffLines: String, Sendable {
        case unstaged, staged
    }

    /// The active repository.
    public struct Repository: Equatable, Sendable {
        public var isBusy = false
        public var ahead = 0
        public var behind = 0
        /// Nil when HEAD is detached.
        public var branch: String?
        public var isUnborn = false
        public var operation = OpKind.none
        public var conflicts = 0
        /// Changed files, the ones git does not know included.
        public var changes = 0
        public var remotes = 0
        /// A remote is on github.com.
        public var isOnGitHub = false
        public var isBisecting = false
        /// How many web pages the remotes have.
        public var remotePages = 0

        public init() {}
    }

    /// The file on screen, when it is in a repository.
    public struct RepositoryFile: Equatable, Sendable {
        public var isBusy = false
        public var isChanged = false
        public var isUntracked = false
        /// It has something to stage.
        public var isUnstaged = false
        public var isConflicted = false
        /// There are lines to show the history of.
        public var hasEditor = false

        public init() {}
    }

    /// The editor of the file on screen.
    public struct EditorFile: Equatable, Sendable {
        public var isDirty = false
        public var isEditable = true
        /// Nil for a file that is not Markdown.
        public var markdownMode: MarkdownViewMode?
        /// From New File, not on disk yet.
        public var isUntitled = false

        public init() {}
    }

    public struct EditorGroups: Equatable, Sendable {
        public var isEnabled = false
        public var count = 1
        public var focusedIndex = 0
        /// The tab on screen can open in a new group.
        public var canSplit = false

        public init() {}
    }

    /// Where the keyboard is, when it is in a code editor.
    public struct EditorFocus: Equatable, Sendable {
        /// In the editor or its find bar.
        public var isFocused = false
        public var isInText = false
        public var isWritable = false

        public init() {}
    }

    public var mode = MenuMode.app
    /// Zero without an open workspace.
    public var folderCount = 0
    public var repository: Repository?
    public var repositoryFile: RepositoryFile?
    public var shownView = ShownView.none
    public var editorFile: EditorFile?
    public var dirtyCount = 0
    public var tabCount = 0
    public var closedTabCount = 0
    public var isTabPinned = false
    public var isLogShown = false
    public var groups = EditorGroups()
    public var shownPanels: Set<SidePanel> = []
    /// Something is open on the left side.
    public var isLeftSideOpen = false
    public var isLeftBarVisible = false
    public var isRightBarVisible = false
    public var isTerminalOpen = false
    public var isGitConsoleOpen = false
    public var diffLines: DiffLines?
    public var editor = EditorFocus()
    public var hasRecent = false

    // From the settings.
    public var blameGutter = false
    public var gitConsole = false
    public var theme = ThemeSetting.system
    public var wordWrap = false
    public var stickyScroll = false
    public var minimap = false
    public var fileIcons = FileIconMode.off
    public var detectIndentation = false
    public var doNotDisturb = false

    /// A window with nothing open, or none at all.
    public init() {}

    public init(_ preferences: Preferences) {
        blameGutter = preferences[Preferences.blameGutter]
        gitConsole = preferences[Preferences.gitConsole]
        theme = preferences[Preferences.theme]
        wordWrap = preferences[Preferences.wordWrap]
        stickyScroll = preferences[Preferences.editorStickyScroll]
        minimap = preferences[Preferences.editorMinimap]
        fileIcons = preferences[Preferences.fileIcons]
        detectIndentation = preferences[Preferences.detectIndentation]
        doNotDisturb = preferences[Preferences.notificationsDoNotDisturb]
    }

    /// What the window's layout says.
    public mutating func read(_ state: WindowState) {
        shownPanels = state.panels.shown
        isLeftSideOpen = state.leftPanel != nil
        isLeftBarVisible = state.isLeftBarVisible
        isRightBarVisible = state.isRightBarVisible
        hasRecent = state.hasRecent
    }
}

extension MenuInputs {
    /// What the tabs say.
    @MainActor
    public mutating func read(_ tabs: TabsStore) {
        shownView = tabs.shown == nil ? .none : .file
        tabCount = tabs.all.count
        closedTabCount = tabs.closedCount
        isTabPinned = tabs.isPinned(tabs.shown)
        dirtyCount = tabs.all.filter(\.isDirty).count
        groups.isEnabled = tabs.splits
        groups.count = tabs.groups.groups.count
        groups.focusedIndex = tabs.groups.focusedIndex
        groups.canSplit = tabs.splits && tabs.groups.canSplit(tabs.shown)
    }

    /// What the editor of the tab that shows says.
    @MainActor
    public mutating func read(_ files: FilesInEditor) {
        guard let shown = files.tabs.shown else {
            return
        }
        var file = EditorFile()
        file.isDirty = files.tabs.all.contains { $0.isDirty && WorkspacePaths.isSame($0.path, shown) }
        switch TabKind(of: shown) {
        case .file:
            file.isEditable = files.file(at: shown)?.isEditable ?? false
        case .untitled:
            file.isUntitled = true
            file.isEditable = files.untitled(at: shown)?.editor.text != nil
        case .commit, .git, .branch, .terminal, .compare: return
        }
        editorFile = file
        editor.isInText = files.keyboardPane != nil
        editor.isFocused = files.findPane != nil
        editor.isWritable = file.isEditable
    }
}

extension WorkspaceStore {
    /// The active repository as the menu bar sees it. Which remotes are web pages comes with parts 30 and 60.
    public var menuRepository: MenuInputs.Repository? {
        guard activeRepository != nil else {
            return nil
        }
        var repository = MenuInputs.Repository()
        repository.isBusy = busy != nil
        repository.remotes = refs?.remotes.count ?? 0
        if let status = activeStatus {
            repository.ahead = status.head.ahead
            repository.behind = status.head.behind
            repository.branch = status.head.branch
            repository.isUnborn = status.head.unborn
            repository.operation = status.op.kind
            repository.conflicts = status.files.filter(\.conflicted).count
            repository.changes = status.files.count
            repository.isBisecting = status.bisect != nil
        }
        return repository
    }
}
