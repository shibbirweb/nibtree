extension MenuState {
    /// The Git menu: what needs a repository, a branch, a remote, an operation or a file.
    mutating func setGit(_ inputs: MenuInputs) {
        let repository = inputs.repository
        setBranches(repository)
        setOperation(repository)
        setChanges(repository)
        setFile(inputs.repositoryFile, blameGutter: inputs.blameGutter)
        setGitHub(repository, hasFile: inputs.repositoryFile != nil)
        // A git command does nothing while another one runs.
        if let repository, repository.isBusy {
            for command in items.keys where command.waitsForGit {
                items[command]?.isEnabled = false
            }
        }
        let isReady = repository.map { !$0.isBusy } ?? false
        let lines = inputs.shownView == .diff && isReady ? inputs.diffLines : nil
        items[.gitLinesStage] = MenuItemState(lines == .unstaged)
        items[.gitLinesDiscard] = MenuItemState(lines == .unstaged)
        items[.gitLinesUnstage] = MenuItemState(lines == .staged)
        // It works on any file in the editor.
        items[.gitGithubCreateGist] = MenuItemState(repository != nil && inputs.editorFile != nil)
    }

    private mutating func set(_ commands: [CommandId], _ isEnabled: Bool) {
        for command in commands {
            items[command] = MenuItemState(isEnabled)
        }
    }

    private mutating func setBranches(_ repository: MenuInputs.Repository?) {
        let repo = repository ?? MenuInputs.Repository()
        let isReady = repository != nil && !repo.isBusy
        let isResting = repo.operation == .none
        let hasCommits = isReady && !repo.isUnborn
        let hasBranch = hasCommits && repo.branch != nil
        let hasRemote = isReady && repo.remotes > 0
        let canSync = hasBranch && hasRemote && isResting

        set([.gitCommit, .gitUpdateProject, .gitBranches, .gitManageRemotes], isReady)
        items[.gitPush] = MenuItemState(canSync, text: Self.counted("Push", repo.ahead, "ahead") + "...")
        items[.gitPull] = MenuItemState(canSync, text: Self.counted("Pull", repo.behind, "behind") + "...")
        items[.gitForcePush] = MenuItemState(canSync)
        set([.gitFetchCurrent, .gitFetch], hasRemote)
        set([.gitMerge, .gitCherryPick, .gitResetHead], hasCommits && isResting)
        set([.gitRebase, .gitInteractiveRebase], hasBranch && isResting)
        set([.gitNewBranch, .gitNewTag], hasCommits)
        items[.gitUndoLast] = MenuItemState(isReady && isResting && !repo.isBisecting)
        items[.gitBisectStart] = MenuItemState(hasCommits && isResting && !repo.isBisecting)
        set([.gitBisectGood, .gitBisectBad, .gitBisectSkip, .gitBisectReset], isReady && repo.isBisecting)
        items[.gitShowLog] = MenuItemState(repository != nil)
        items[.gitShowReflog] = MenuItemState(repository != nil && !repo.isUnborn)
        items[.gitOpenRemote] = MenuItemState(repo.remotePages > 0)
        items[.gitClone] = MenuItemState(true)
        set(
            [
                .gitWorktreeNew, .gitWorktreePrune, .gitSubmoduleInit, .gitSubmoduleUpdate, .gitSubmoduleUpdateRemote,
                .gitSubmoduleSync, .gitSubmoduleAdd, .gitSubmoduleRemove, .gitLfsTrack, .gitLfsUntrack, .gitLfsPull,
                .gitLfsFetch, .gitLfsPrune, .gitLfsInstall,
            ], isReady && isResting)
        set([.gitWorktreeShow, .gitSubmoduleOpen], repository != nil)
    }

    /// "Pull (2 behind)", or "Pull" when there is nothing to pull.
    static func counted(_ label: String, _ count: Int, _ word: String) -> String {
        count > 0 ? "\(label) (\(count) \(word))" : label
    }

    /// The items that show only while they apply, named after what is going on.
    private mutating func setOperation(_ repository: MenuInputs.Repository?) {
        let isReady = repository.map { !$0.isBusy } ?? false
        let conflicts = repository?.conflicts ?? 0
        let name: String? =
            switch repository?.operation ?? OpKind.none {
            case .merge: "Merge"
            case .rebase: "Rebase"
            case .cherryPick: "Cherry-Pick"
            case .revert: "Revert"
            case .none, .other, .unknown: nil
            }
        items[.gitResolveConflicts] = MenuItemState(isReady && conflicts > 0, visible: conflicts > 0)
        items[.gitContinueOp] = MenuItemState(
            isReady && name != nil && conflicts == 0, text: name.map { "Continue \($0)" } ?? "Continue",
            visible: name != nil)
        items[.gitAbortOp] = MenuItemState(
            isReady && name != nil, text: name.map { "Abort \($0)" } ?? "Abort", visible: name != nil)
        items[.gitSkipCommit] = MenuItemState(isReady, visible: repository?.operation == .rebase)
    }

    private mutating func setChanges(_ repository: MenuInputs.Repository?) {
        let isReady = repository.map { !$0.isBusy } ?? false
        let hasCommits = isReady && !(repository?.isUnborn ?? true)
        let hasChanges = (repository?.changes ?? 0) > 0
        set([.gitPatchCreate, .gitStash], hasCommits && hasChanges)
        items[.gitPatchCreateFromCommit] = MenuItemState(hasCommits)
        set([.gitPatchApply, .gitPatchApplyClipboard, .gitUnstash], isReady)
        set([.gitShelve, .gitRollback], isReady && hasChanges)
        set([.gitShowShelf, .gitShowLocalChanges], repository != nil)
    }

    /// The submenu Current File.
    private mutating func setFile(_ repositoryFile: MenuInputs.RepositoryFile?, blameGutter: Bool) {
        let file = repositoryFile ?? MenuInputs.RepositoryFile()
        let isReady = repositoryFile != nil && !file.isBusy
        let isVersioned = repositoryFile != nil && !file.isUntracked
        items[.gitFileCommit] = MenuItemState(isReady && file.isChanged && !file.isConflicted)
        items[.gitFileAdd] = MenuItemState(isReady && file.isUnstaged)
        items[.gitFileAnnotate] = MenuItemState(isVersioned, checked: isVersioned && blameGutter)
        items[.gitFileShowDiff] = MenuItemState(repositoryFile != nil && file.isChanged)
        set([.gitFileCompareRevision, .gitFileCompareBranch, .gitFileHistory], isVersioned)
        items[.gitFileHistorySelection] = MenuItemState(isVersioned && file.hasEditor)
        items[.gitFileRollback] = MenuItemState(
            isReady && file.isChanged && !file.isUntracked && !file.isConflicted)
    }

    /// The submenu shows for every repository: Share Project is for one that is not on GitHub.
    private mutating func setGitHub(_ repository: MenuInputs.Repository?, hasFile: Bool) {
        let isReady = repository.map { !$0.isBusy } ?? false
        let isOnGitHub = repository?.isOnGitHub ?? false
        items[.gitGithubShare] = MenuItemState(isReady && !isOnGitHub, visible: repository != nil)
        items[.gitGithubSyncFork] = MenuItemState(isReady && isOnGitHub)
        set([.gitGithubOpen, .gitGithubPullRequests], isOnGitHub)
        items[.gitGithubCreatePullRequest] = MenuItemState(isOnGitHub && repository?.branch != nil)
        items[.gitGithubCopyLink] = MenuItemState(isOnGitHub && hasFile)
    }
}
