/// Waits for a scene, so that one that never comes to rest ends with the reason instead of hanging CI.
@MainActor
public enum SceneWait {
    /// Asks `unfinished` again and again until it has nothing to say. After `limit` it throws what it said last.
    public static func untilDone(
        within limit: Duration, every pause: Duration = .milliseconds(100), _ unfinished: () throws -> String?
    ) async throws {
        let end = ContinuousClock.now + limit
        while let reason = try unfinished() {
            if ContinuousClock.now > end {
                throw SceneProblem("Not at rest after \(limit): \(reason)")
            }
            try await Task.sleep(for: pause)
        }
    }
}

extension WorkspaceStore {
    /// What is still read, in words, or nil when nothing is.
    public var unfinished: String? {
        if let openingCard {
            return openingCard.title
        }
        if let loadingChanges {
            return OpeningProgress.loadingChanges(done: loadingChanges.done, total: loadingChanges.total)
        }
        let unread = repositories.first { repo in
            statuses[repo.root] == nil && !problems.contains { $0.source == .status(repoRoot: repo.root) }
        }
        return unread.map { "reading the status of \($0.name)" }
    }

    /// Does a scene's `activate`.
    public func activate(_ relativePath: String) async throws {
        await setActiveRepository(root: try repository(at: relativePath).root)
    }

    /// A repository by its path in the open folder.
    fileprivate func repository(at relativePath: String) throws -> RepoInfo {
        guard let repository = repositories.first(where: { $0.relativePath == relativePath }) else {
            throw SceneProblem("No repository at \"\(relativePath)\"")
        }
        return repository
    }
}

extension FilesInEditor {
    /// Does a scene's `editText`: false while the tab has no editor yet.
    public func edit(forScene text: String) -> Bool {
        guard let shown = editor(of: tabs.shown)?.text else {
            return false
        }
        shown.apply([TextChange(from: 0, to: shown.length, insert: text)])
        return true
    }

    /// The view of the text that shows; nil while there is none.
    public var paneForScene: (any EditorPane)? { editor(of: tabs.shown)?.panes.values.first }

    /// What a picture still waits for, in words, or nil.
    public var unfinished: String? {
        for active in tabs.groups.groups.compactMap(\.active) {
            if let file = file(at: active), file.details == nil, file.problem == nil {
                return "reading \(file.name)"
            }
            if let text = untitled(at: active), text.editor.text == nil, text.problem == nil {
                return "opening an Untitled tab"
            }
        }
        return nil
    }
}

extension ChangesStore {
    /// Does a scene's `fold`, by the row a person would click.
    public func fold(_ fold: PictureScene.Fold, in workspace: WorkspaceStore) throws {
        let repoRoot: String?
        switch fold {
        case .cleanRepositories: repoRoot = nil
        case .repository(let path), .group(_, let path): repoRoot = try workspace.repository(at: path).root
        }
        let row = list(of: workspace).rows.first { row in
            switch (row, fold) {
            case (.cleanRepositories, .cleanRepositories): true
            case (.repository(let repo, _, _, _), .repository): repo.root == repoRoot
            case (.group(let group, let root, _, _), .group(let wanted, _)): group == wanted && root == repoRoot
            default: false
            }
        }
        guard let row else {
            throw SceneProblem("Nothing to fold for \(fold)")
        }
        toggle(row)
    }

    /// Does a scene's `selectFile`. Its `repoRoot` is the repository's path in the open folder.
    public func select(_ wanted: FileSelection, in workspace: WorkspaceStore) throws {
        let picked = FileSelection(
            repoRoot: try workspace.repository(at: wanted.repoRoot).root, path: wanted.path, area: wanted.area)
        let list = list(of: workspace)
        guard list.selectable.contains(picked) else {
            throw SceneProblem("No \(wanted.area.rawValue) file \"\(wanted.path)\" in the list")
        }
        select(picked, in: list)
    }

    /// The file that a scene names, with its repository's root.
    public func file(
        _ wanted: FileSelection, in workspace: WorkspaceStore
    ) throws -> (repoRoot: String, status: FileStatus) {
        let repoRoot = try workspace.repository(at: wanted.repoRoot).root
        let named = FileSelection(repoRoot: repoRoot, path: wanted.path, area: wanted.area)
        guard let status = ChangeSelection.file(named, in: list(of: workspace).sections) else {
            throw SceneProblem("No \(wanted.area.rawValue) file \"\(wanted.path)\" in the list")
        }
        return (repoRoot, status)
    }

    /// The words that the header, its open menu, the Shortcuts window and the list show, to find a scene's `waitFor`.
    public func shownWords(
        in workspace: WorkspaceStore, openMenu: HeaderMenu? = nil, showsShortcuts: Bool = false
    ) -> [String] {
        let list = list(of: workspace)
        var words = workspace.workspace.map { [$0.name] } ?? []
        if showsShortcuts {
            words += ShortcutHelp.sections([:]).flatMap(\.rows).map(\.label)
        }
        for line in openMenu.map({ workspace.lines(of: $0) }) ?? [] {
            if case .item(let item) = line {
                words += [item.label, item.hint].compactMap { $0 }
            }
        }
        if let active = workspace.activeRepository {
            words += [active.name, ChangeWords.headerBranch(workspace.activeStatus?.head)]
        }
        if !workspace.folders.isEmpty, workspace.repositories.isEmpty {
            words.append("No git repository")
        }
        for row in list.rows {
            switch row {
            case .repository(let repo, _, _, _), .cleanRepository(let repo, _, _): words.append(repo.name)
            case .group(let group, _, _, _): words.append(group.title)
            case .file(let file, _, _): words.append(FilePath.split(file.path).name)
            case .nothing(let title): words.append(title)
            case .cleanRepositories: words.append("No Changes")
            }
        }
        return words
    }
}
