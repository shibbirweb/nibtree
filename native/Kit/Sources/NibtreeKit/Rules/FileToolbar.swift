/// Which parts of a file's toolbar show (`src/lib/views/files/fileToolbar.ts`): the setting for each, and what the file
/// allows.
public struct FileToolbar: Equatable, Sendable {
    public var breadcrumbs = true
    public var badges = true
    public var changes = true
    public var blame = true
    public var copyPath = true
    public var markdownView = true
    /// The row to format Markdown under the bar. It is a row of its own, so it also shows without the bar.
    public var markdownFormat = true

    /// The bar itself: with nothing in it there is none.
    public var isShown: Bool { breadcrumbs || badges || changes || blame || copyPath || markdownView }

    init() {}

    public init(_ preferences: Preferences, hasGitTools: Bool, isMarkdown: Bool) {
        var switches = FileToolbar()
        switches.breadcrumbs = preferences[Preferences.fileToolbarBreadcrumbs]
        switches.badges = preferences[Preferences.fileToolbarBadges]
        switches.changes = preferences[Preferences.fileToolbarChanges]
        switches.blame = preferences[Preferences.fileToolbarBlame]
        switches.copyPath = preferences[Preferences.fileToolbarCopyPath]
        switches.markdownView = preferences[Preferences.fileToolbarMarkdownView]
        switches.markdownFormat = preferences[Preferences.fileToolbarMarkdownFormat]
        self = switches.placed(
            preferences[Preferences.fileToolbar], hasGitTools: hasGitTools, isMarkdown: isMarkdown)
    }

    /// `hasGitTools` is for a text in a repository, `isMarkdown` for one that can be shown as a page.
    func placed(_ placement: FileToolbarPlacement, hasGitTools: Bool, isMarkdown: Bool) -> FileToolbar {
        let isPlaced = placement != .none
        var parts = self
        parts.breadcrumbs = isPlaced && breadcrumbs
        parts.badges = isPlaced && badges
        parts.changes = isPlaced && changes && hasGitTools
        parts.blame = isPlaced && blame && hasGitTools
        parts.copyPath = isPlaced && copyPath
        parts.markdownView = isPlaced && markdownView && isMarkdown
        parts.markdownFormat = markdownFormat && isMarkdown
        return parts
    }
}
