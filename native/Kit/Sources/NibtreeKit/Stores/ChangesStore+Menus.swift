/// The menus of the Changes list, and Add to .gitignore, which the Files panel has too (`rowMenu` and `headerMenu` in
/// `RepoSection.svelte`, `src/lib/ignore/ignoreActions.ts`).
extension ChangesStore {
    /// A right click on a file. It selects nothing.
    public func menu(for file: FileStatus, in group: ChangeGroup, repoRoot: String) -> [ChangesMenuLine] {
        ChangesMenu.lines(for: file, in: group, repoRoot: repoRoot, isBusy: isBusy)
    }

    /// A right click on a repository.
    public func menu(forRepository repoRoot: String) -> [ChangesMenuLine] {
        ChangesMenu.lines(
            isActive: workspace?.activeRepository?.root == repoRoot,
            hasConflicts: workspace?.statuses[repoRoot]?.files.contains(where: \.conflicted) ?? false)
    }

    /// The tooltip of a repository: where it is, its branch, and whether it is the active one.
    public func title(ofRepository repo: RepoInfo) -> String {
        let branch = ChangeWords.branch(workspace?.statuses[repo.root]?.head)
        // The line of one without changes says no branch in the current app either.
        let hasChanges = !(workspace?.statuses[repo.root]?.files.isEmpty ?? true)
        return [
            repo.root, branch.isEmpty || !hasChanges ? nil : "on \(branch)",
            workspace?.activeRepository?.root == repo.root ? "active repository" : nil,
        ]
        .compactMap { $0 }.joined(separator: ", ")
    }

    public func perform(_ action: ChangesMenuItem.Action, on file: FileStatus, in repoRoot: String) async {
        switch action {
        case .stage: await stage([file], in: repoRoot)
        case .unstage: await unstage([file], in: repoRoot)
        case .discard: await discard([file], in: repoRoot)
        case .copyPath: copyPath(file.path)
        case .activateRepository, .waiting: break
        }
    }

    public func perform(_ action: ChangesMenuItem.Action, onRepository repoRoot: String) async {
        switch action {
        case .activateRepository: await workspace?.setActiveRepository(root: repoRoot)
        case .copyPath: copyPath(repoRoot)
        case .stage, .unstage, .discard, .waiting: break
        }
    }

    private func copyPath(_ path: String) {
        let isCopied = host.copyText(path)
        workspace?.tell(
            isCopied ? WorkspaceNote(.success, "Path copied") : WorkspaceNote(.error, "Could not copy path"))
    }

    // MARK: Ignoring

    /// Writes a pattern into an ignore file. Files that git has already stay in it, whatever the pattern says, so it
    /// asks whether they should leave.
    public func ignore(_ choice: IgnoreChoice, in target: IgnoreTarget, of repoRoot: String) async {
        guard let workspace, workspace.busy == nil else {
            return
        }
        let outcome = await workspace.run(
            "Add to \(target.fileName)", in: repoRoot,
            success: { (outcome: IgnoreOutcome) in
                WorkspaceNote(.success, IgnoreWords.added(outcome, pattern: choice.pattern, to: target))
            },
            { repoPath -> IgnoreOutcome in
                try await workspace.client.addToIgnore(
                    repoPath: repoPath, patterns: [choice.pattern], target: target, filePaths: [choice.scopePath])
            })
        guard let outcome else {
            return
        }
        // It may be open in a tab.
        workspace.tabs.touched(.files([outcome.ignoreFile]))
        let trackedPaths = outcome.trackedPaths
        guard !trackedPaths.isEmpty, await host.dialogs.confirm(IgnoreWords.untrackQuestion(trackedPaths)) else {
            return
        }
        await workspace.run(
            "Remove from Git", in: repoRoot,
            success: { _ in WorkspaceNote(.success, IgnoreWords.untracked(trackedPaths)) },
            { repoPath in
                try await workspace.client.untrackFiles(repoPath: repoPath, filePaths: trackedPaths)
            })
    }

    /// Edit .gitignore: the file in a tab that stays, created empty when there is none.
    public func editIgnoreFile(of repoRoot: String) async {
        guard let workspace else {
            return
        }
        let filePath: String? = await workspace.run("Open .gitignore", in: repoRoot) { repoPath in
            try await workspace.client.ensureIgnoreFile(repoPath: repoPath, target: .gitignore)
        }
        if let filePath {
            host.openFile(filePath)
        }
    }

    // MARK: Going to a row

    /// Someone picked a row: Back comes back to it.
    public func pick(_ selection: FileSelection, in list: ChangesList) {
        select(selection, in: list)
        host.record(
            .change(NavPlace.Change(repoRoot: selection.repoRoot, path: selection.path, area: selection.area, line: 0)))
    }

    /// Back or Forward goes to a change: its row, in a panel that shows. The keyboard stays where it is.
    func show(_ change: NavPlace.Change) -> NavHistory.Outcome {
        guard let workspace else {
            return .gone
        }
        let wanted = FileSelection(repoRoot: change.repoRoot.path, path: change.path.path, area: change.area)
        guard ChangeSelection.file(wanted, in: list(of: workspace).sections) != nil else {
            return .gone
        }
        host.showPanel()
        if !layout.isRepositoryOpen(wanted.repoRoot) {
            layout.toggleRepository(wanted.repoRoot)
        }
        let group: ChangeGroup = wanted.area == .staged ? .staged : .unstaged
        if !layout.isOpen(group, in: wanted.repoRoot) {
            layout.toggle(group, in: wanted.repoRoot)
        }
        select(wanted, in: list(of: workspace))
        reveals += 1
        return .shown
    }

    /// Lets Back and Forward come here.
    public func serve(_ navigation: NavigationStore) {
        host.record = { [weak navigation] in navigation?.record($0) }
        navigation.showOther = { [weak self] place in
            guard case .change(let change) = place else {
                return .gone
            }
            return self?.show(change) ?? .gone
        }
    }
}
