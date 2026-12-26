/// What a person does in the Files panel (`src/lib/views/files/FileExplorer.svelte`).
extension FilesStore {
    /// The rows that are open, by their paths.
    public var expandedPaths: [String] { tree.expanded.map(\.path) }

    /// The one workspace folder, whose content is the top level; nil with several.
    var singleRoot: PathKey? {
        workspace.folders.count == 1 ? workspace.folders.first.map { PathKey($0.root) } : nil
    }

    /// Said instead of the rows once an empty folder was read.
    public var emptyWords: String {
        singleRoot.flatMap { tree.children[$0] } == nil ? "" : "This folder is empty."
    }

    /// Why the workspace folder could not be read, in place of the rows.
    public var rootError: String? {
        singleRoot.flatMap { tree.rootErrors[$0] }
    }

    /// Next to a repository's name: its branch, or its commit without one.
    public func branch(of entry: TreeEntry) -> String? {
        guard entry.isRepo, let head = workspace.statuses[entry.path]?.head else {
            return nil
        }
        return head.branch ?? head.shortId
    }

    public func isTruncated(_ entry: TreeEntry) -> Bool {
        entry.isDir && tree.truncated.contains(PathKey(entry.path))
    }

    // MARK: Opening and closing

    public func setExpanded(_ dirPaths: [String]) {
        let roots = self.roots
        let opened = change { $0.setExpanded(dirPaths, roots: roots) }
        guard !opened.isEmpty else {
            return
        }
        Task {
            await load(opened)
        }
    }

    func toggle(_ dirPath: String) {
        let key = PathKey(dirPath)
        let others = tree.expanded.filter { $0 != key }
        setExpanded(others.map(\.path) + (others.count == tree.expanded.count ? [dirPath] : []))
    }

    public func collapseAll() {
        let roots = self.roots
        change { $0.collapseAll(roots: roots) }
    }

    // MARK: Clicks and keys

    /// The tree selected other rows. One row alone is also where a Shift range starts.
    public func select(_ paths: [String]) {
        selection.paths = Set(paths.map { PathKey($0) })
        selection.anchor = paths.count == 1 ? PathKey(paths[0]) : selection.anchor ?? paths.first.map { PathKey($0) }
    }

    public func setFocus(_ path: String?) {
        selection.focus = path.map { PathKey($0) }
    }

    /// A click on a row, which the tree has selected already. With Cmd or Shift that is all.
    public func click(_ entry: TreeEntry, command: Bool, shift: Bool) {
        if shift {
            return
        }
        if command {
            // A Shift range from the keyboard starts at the row clicked last.
            selection.anchor = PathKey(entry.path)
            return
        }
        activate(entry)
    }

    /// A plain click, or Return: opens a file, opens or closes a folder.
    func activate(_ entry: TreeEntry) {
        selection = .only(PathKey(entry.path))
        if entry.deleted {
            workspace.tell(
                WorkspaceNote(
                    .info, "\(entry.name) was deleted",
                    detail: "Restore or stage the deletion from the Changes view."))
        } else if entry.isDir {
            toggle(entry.path)
        } else {
            openFile(entry.path, false)
        }
    }

    /// Return on the row that has the keyboard. False without one.
    public func activateFocused() -> Bool {
        guard let entry = focusedEntry else {
            return false
        }
        activate(entry)
        return true
    }

    /// A double click on a file.
    public func openPinned(_ entry: TreeEntry) {
        if !entry.deleted {
            openFile(entry.path, true)
        }
    }

    /// Shift+Up is -1, Shift+Down is 1.
    public func extendSelection(by step: Int) {
        selection = selection.extended(by: step, in: shownEntries.map { PathKey($0.path) })
    }

    // MARK: Select Opened File

    /// Whether there is one: the file in the editor lies in the workspace.
    public var hasOpenedFile: Bool { openedFolder != nil }

    private var openedFolder: WorkspaceFolder? {
        openedFile.flatMap { WorkspacePaths.folder(for: $0, in: workspace.folders) }
    }

    /// Opens the folders down to the file in the editor and gives its path once it is a row. Nil when there is none;
    /// one that is not listed is told.
    public func findOpenedFile() async -> String? {
        guard let filePath = openedFile, let folder = openedFolder else {
            return nil
        }
        let dirPaths = FoldersToOpen.folders(from: folder.root, to: filePath)
        change { $0.open(dirPaths) }
        await load(dirPaths.filter { tree.children[PathKey($0)] == nil })
        if shownEntries.contains(where: { WorkspacePaths.isSame($0.path, filePath) }) {
            return filePath
        }
        let isCut = tree.truncated.contains(PathKey(FilePath.parent(of: filePath)))
        workspace.tell(
            WorkspaceNote(
                .info, "\(FilePath.split(filePath).name) is not in the list",
                detail: isCut
                    ? "Its folder has more than 5000 entries, and only the first 5000 are shown."
                    : "Its folder could not be read."))
        return nil
    }

    public func selectOnly(_ path: String) {
        selection = .only(PathKey(path))
    }

    // MARK: Scenes

    private func row(endingIn relativePath: String) -> TreeEntry? {
        shownEntries.first { $0.path.hasSuffix("/\(relativePath)") }
    }

    /// Whether everything is read and there is a row whose path ends like this.
    public func isReady(toClick relativePath: String) -> Bool {
        unfinished == nil && row(endingIn: relativePath) != nil
    }

    /// The row whose path ends like this.
    public func entry(endingIn relativePath: String) throws -> TreeEntry {
        guard let entry = row(endingIn: relativePath) else {
            throw SceneProblem("No row \"\(relativePath)\" in the Files panel")
        }
        return entry
    }

    /// Does a scene's `clickFile`: a click on that row.
    public func click(_ relativePath: String) throws {
        activate(try entry(endingIn: relativePath))
    }

    /// Does a scene's `addFile`: a Cmd+click on that row.
    public func add(_ relativePath: String) throws {
        selection = selection.toggled(PathKey(try entry(endingIn: relativePath).path))
    }

    /// The names of the rows, to find a scene's `waitFor`.
    public var shownWords: [String] {
        isShown ? shownEntries.map(\.name) : []
    }
}
