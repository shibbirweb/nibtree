/// How a row of the Files panel looks (`src/lib/views/files/explorerLook.ts`): its git tone and status letter, or a dot
/// on a folder with changes; struck through when deleted, faded while cut, faint when ignored; the LFS tag, the full
/// path as its tooltip, and a quiet highlight while it is the file in the editor.
public struct FileRowLook: Equatable, Sendable {
    public let tone: FileTone?
    public let isDeleted: Bool
    /// The status letter of a file.
    public let badge: String?
    public let badgeTitle: String?
    public let hasDot: Bool
    public let isCut: Bool
    public let isIgnored: Bool
    public let isFolderRoot: Bool
    public let isRepo: Bool
    public let tag: String?
    public let title: String
    public let isOpen: Bool

    /// `cutPaths` come with part 15 and `lfsPaths` with part 48.
    public init(
        _ entry: TreeEntry, changes: WorkspaceTones, cutPaths: Set<PathKey> = [], lfsPaths: Set<PathKey> = [],
        openPath: String?
    ) {
        let key = PathKey(entry.path)
        let tone: FileTone? = entry.deleted ? .deleted : entry.ignored ? nil : changes.tone(of: entry.path)
        let mark = entry.isDir ? nil : changes.mark(of: entry.path)
        self.tone = tone
        isDeleted = entry.deleted
        badge = mark?.letter
        badgeTitle = mark?.title ?? (tone == nil ? nil : "Contains changes")
        hasDot = entry.isDir && tone != nil
        isCut = cutPaths.contains(key)
        isIgnored = entry.ignored
        isFolderRoot = entry.isFolderRoot
        isRepo = entry.isRepo
        tag = !entry.isDir && lfsPaths.contains(key) ? "LFS" : nil
        title = entry.path
        isOpen = openPath.map { WorkspacePaths.isSame($0, entry.path) } ?? false
    }
}
