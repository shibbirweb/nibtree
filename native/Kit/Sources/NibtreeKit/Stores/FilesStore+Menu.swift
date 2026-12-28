/// The menus and the file operation keys of the Files panel.
extension FilesStore {
    /// The selected rows that show, top down.
    var selectedEntries: [TreeEntry] {
        selection.paths.isEmpty ? [] : shownEntries.filter { selection.paths.contains(PathKey($0.path)) }
    }

    /// The row that the keyboard is on.
    var focusedEntry: TreeEntry? {
        selection.focus.flatMap { focus in shownEntries.first { PathKey($0.path) == focus } }
    }

    /// The menu of a right click on a row, with the rows it is for: all that are selected when it is one of several,
    /// else it alone, which is selected then.
    public func openMenu(
        on entry: TreeEntry, splitEditor: Bool
    ) -> (lines: [FilesMenuLine], targets: [TreeEntry]) {
        let menu = FilesMenu(canPaste: !clipboard.paths.isEmpty)
        let key = PathKey(entry.path)
        let selected = selection.paths.contains(key) ? selectedEntries : []
        if selected.count > 1 {
            return (menu.lines(forSeveral: selected), selected)
        }
        selection = .only(key)
        var row = FilesMenu.Row()
        row.isExpanded = tree.expanded.contains(key)
        row.isConflicted = changes.tone(of: entry.path) == .conflict
        row.isActive = workspace.activeRepository?.root == entry.path
        let place = WorkspacePaths.locate(entry.path, in: workspace.repositories)
        row.pathInRepository = place?.path
        row.repoRoot = place?.repository.root ?? ""
        row.relativePath = relativePath(of: entry)
        row.splitEditor = splitEditor
        return (menu.lines(for: entry, row), [entry])
    }

    /// The menu below the rows, for the one workspace folder; nil with several.
    public func openMenuBelowRows() -> (lines: [FilesMenuLine], targets: [TreeEntry])? {
        guard let singleRoot else {
            return nil
        }
        selection = .none
        let root = TreeEntry(
            name: FilePath.split(singleRoot.path).name, path: singleRoot.path, isDir: true, isFolderRoot: true)
        return (FilesMenu(canPaste: !clipboard.paths.isEmpty).lines(below: root), [root])
    }

    private func relativePath(of entry: TreeEntry) -> String {
        WorkspacePaths.folder(for: entry.path, in: workspace.folders)
            .map { WorkspacePaths.relative(to: $0.root, entry.path) } ?? entry.path
    }

    /// Does what an item says. False for what only the window can do: Finder, its panels and its dialogs.
    public func perform(_ action: FilesMenuItem.Action, on targets: [TreeEntry]) async -> Bool {
        if case .run(let op) = action {
            await run(op, on: targets)
            return true
        }
        guard let entry = targets.first else {
            return true
        }
        switch action {
        case .toggle: toggle(entry.path)
        case .open: openFile(entry.path, true)
        case .openPreview: openFile(entry.path, false)
        case .openToSide: openToSide(targets.filter { !$0.isDir && !$0.deleted }.map(\.path))
        case .copyPath: copyText(entry.path)
        case .copyRelativePath: copyText(relativePath(of: entry))
        case .activateRepository: await workspace.setActiveRepository(root: entry.path)
        case .initializeRepository: await workspace.initializeRepository(in: entry.path)
        case .removeFolder: await workspace.removeFolder(root: entry.path)
        case .run, .waiting: break
        case .showInChanges, .reveal, .addFolder: return false
        }
        return true
    }

    // MARK: Keys

    /// A question stands over the panel.
    public var isAsking: Bool { host.dialogs.active != nil }

    /// A key in the tree. False leaves it to the tree and the app; Escape is only used while something is cut.
    public func press(_ key: FileKey) -> Bool {
        guard !isAsking, let keyOp = FileOps.keyOp(key) else {
            return false
        }
        switch keyOp {
        case .clearCut:
            guard clipboard.mode == .cut else {
                return false
            }
            clipboard.clear()
        case .run(let op):
            runOnSelection(op)
        }
        return true
    }

    /// An operation of a key or of the Edit menu: Paste and Rename are for the row with the keyboard, the others for
    /// all that are selected.
    public func runOnSelection(_ op: FileOp) {
        guard !isAsking else {
            return
        }
        let targets = op == .paste || op == .rename ? [focusedEntry].compactMap { $0 } : selectedEntries
        Task {
            await run(op, on: targets)
        }
    }
}
