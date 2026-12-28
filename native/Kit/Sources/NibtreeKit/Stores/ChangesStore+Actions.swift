import Foundation

/// What the buttons, keys and menus of the Changes list do with files (`src/lib/views/changes/mutations.ts`). Each acts
/// on the repository of its row, whichever is active, and only its status is read again.
extension ChangesStore {
    /// While something runs, buttons and keys start nothing more.
    public var isBusy: Bool { workspace?.busy != nil }

    /// The repository someone works in, once it may start.
    private func begin(in repoRoot: String) -> WorkspaceStore? {
        guard let workspace, workspace.busy == nil, workspace.repositories.contains(where: { $0.root == repoRoot })
        else {
            return nil
        }
        workedIn = repoRoot
        return workspace
    }

    public func stage(_ files: [FileStatus], in repoRoot: String) async {
        guard !files.isEmpty, let workspace = begin(in: repoRoot) else {
            return
        }
        await workspace.run("Stage", in: repoRoot, refresh: .status) { repoPath in
            try await workspace.client.stageFiles(repoPath: repoPath, filePaths: files.map(\.path))
        }
    }

    public func unstage(_ files: [FileStatus], in repoRoot: String) async {
        guard !files.isEmpty, let workspace = begin(in: repoRoot) else {
            return
        }
        await workspace.run("Unstage", in: repoRoot, refresh: .status) { repoPath in
            try await workspace.client.unstageFiles(repoPath: repoPath, filePaths: ChangePaths.unstage(files))
        }
    }

    /// Asks, then discards the unstaged changes of these files. It cannot be undone, so the status is read again after
    /// the yes, and only what is still as it was asked about is sent.
    public func discard(_ files: [FileStatus], in repoRoot: String) async {
        let asked = ChangePaths.discardable(files)
        guard !asked.isEmpty, let workspace, workspace.busy == nil else {
            return
        }
        let repoName = workspace.repositories.count > 1
            ? workspace.repositories.first { $0.root == repoRoot }?.name : nil
        guard await host.dialogs.confirm(DiscardWords.question(asked, repoName: repoName)) else {
            return
        }
        guard begin(in: repoRoot) != nil else {
            workspace.tell(
                WorkspaceNote(.info, "Nothing was discarded", detail: "Something else is running. Try again after it."))
            return
        }
        let discarded = await workspace.run(
            "Discard", in: repoRoot, refresh: .status,
            success: { (left: [FileStatus]) in
                DiscardWords.note(discarded: left.count, left: asked.count - left.count)
            },
            { repoPath -> [FileStatus] in
                let now = try await workspace.client.getStatus(repoPath: repoPath).status?.files ?? []
                let left = ChangePaths.stillDiscardable(asked, now: now)
                guard !left.isEmpty else {
                    return left
                }
                let paths = ChangePaths.discard(left)
                try await workspace.client.discardFiles(
                    repoPath: repoPath, trackedPaths: paths.tracked, untrackedPaths: paths.untracked)
                return left
            })
        // One that failed may have written some of them.
        let written = (discarded ?? asked).map { WorkspacePaths.join(repoRoot, $0.path) }
        if !written.isEmpty {
            workspace.tabs.touched(.files(written))
            workspace.filesWritten(written)
        }
    }

    /// A double click, Return or Space. A conflict opens the merge tool in part 40.
    public func activate(_ file: FileStatus, in group: ChangeGroup, repoRoot: String) async {
        switch group {
        case .conflicts: break
        case .staged: await unstage([file], in: repoRoot)
        case .unstaged: await stage([file], in: repoRoot)
        }
    }

    /// The Refresh button of a repository.
    public func refresh(_ repoRoot: String) async {
        guard let workspace, !refreshing.contains(repoRoot) else {
            return
        }
        refreshing.insert(repoRoot)
        workspace.treeChanged([repoRoot])
        await workspace.refreshRepository(repoRoot, refs: true)
        refreshing.remove(repoRoot)
    }

    /// Git > Current File > Add to Git.
    public func addToGit(_ absolutePath: String) async {
        guard let (repoRoot, file) = workspace?.change(at: absolutePath), let workspace = begin(in: repoRoot) else {
            return
        }
        await workspace.run(
            "Add to Git", in: repoRoot, success: { _ in WorkspaceNote(.success, "Added \(file.path)") },
            { repoPath in try await workspace.client.stageFiles(repoPath: repoPath, filePaths: [file.path]) })
    }

    // MARK: Keys

    /// A key while the list has the keyboard; false leaves it to others. `isRepeat` is one that is held: it moves on,
    /// but never stages row after row.
    public func press(_ key: ChangesKey, isRepeat: Bool = false) -> Bool {
        guard let workspace, host.dialogs.active == nil else {
            return false
        }
        let list = list(of: workspace)
        switch key {
        case .up, .down:
            if moveSelection(by: key == .down ? 1 : -1, in: list) {
                reveals += 1
            }
        case .activate, .discard:
            guard !isRepeat, let selected = list.selected,
                let file = ChangeSelection.file(selected, in: list.sections)
            else {
                return true
            }
            let group: ChangeGroup = selected.area == .staged ? .staged : .unstaged
            Task {
                if key == .activate {
                    await activate(file, in: group, repoRoot: selected.repoRoot)
                } else if group == .unstaged {
                    await discard([file], in: selected.repoRoot)
                }
            }
        }
        return true
    }
}

public enum ChangesKey: Hashable, Sendable {
    case up, down
    /// Return or Space.
    case activate
    /// Delete or Backspace.
    case discard
}

extension WorkspaceStore {
    /// The change of a file by its absolute path: by its bytes, else as git writes the name on a Mac.
    func change(at absolutePath: String) -> (repoRoot: String, file: FileStatus)? {
        guard let place = WorkspacePaths.locate(absolutePath, in: repositories),
            let files = statuses[place.repository.root]?.files
        else {
            return nil
        }
        for name in [place.path, place.path.precomposedStringWithCanonicalMapping] {
            if let file = files.first(where: { WorkspacePaths.isSame($0.path, name) }) {
                return (place.repository.root, file)
            }
        }
        return nil
    }

    /// What the menu bar knows of the file on the screen; nil outside of every repository.
    public func menuFile(at absolutePath: String?) -> MenuInputs.RepositoryFile? {
        guard let absolutePath, WorkspacePaths.locate(absolutePath, in: repositories) != nil else {
            return nil
        }
        let status = change(at: absolutePath)?.file
        var file = MenuInputs.RepositoryFile()
        file.isBusy = busy != nil
        file.isChanged = status != nil
        file.isUntracked = status?.unstaged == .untracked
        file.isUnstaged = status?.unstaged != nil
        file.isConflicted = status?.conflicted ?? false
        return file
    }
}
