/// What `state.json` has of a workspace's tabs.
struct SavedTabs: Equatable {
    let workspaceId: String
    let session: TabSession
}

/// The tabs of each workspace are saved, and open again with it (Settings, Editor, Reopen tabs on start).
extension TabsStore {
    private var reopens: Bool { settings.preferences[Preferences.reopenTabsOnStart] }

    func foldersChanged(_ change: FolderChange) {
        guard let opened = workspace.workspace else {
            return
        }
        switch change {
        case .opened:
            // Until the tabs are back there is nothing to write: no tabs never replace the saved ones by themselves.
            saved = SavedTabs(workspaceId: opened.id, session: TabSession())
            editors.opened(opened.id)
            let session = workspace.session
            isRestoring = true
            Task {
                await restore(in: session)
                if session == workspace.session {
                    isRestoring = false
                }
            }
        case .changed:
            // With other folders it is another workspace, which the tabs are saved for too.
            if saved?.workspaceId != opened.id {
                saved = SavedTabs(workspaceId: opened.id, session: TabSession())
                editors.renamed(opened.id)
                saveSoon()
            }
        }
    }

    // MARK: Saving

    func saveSoon() {
        saving?.cancel()
        saving = Task { [weak self, saveDelay] in
            try? await Task.sleep(for: saveDelay)
            if !Task.isCancelled {
                self?.saveNow()
            }
        }
    }

    /// Gives the tabs to the settings, which write them. The window calls it before it closes.
    public func saveNow() {
        saving?.cancel()
        saving = nil
        guard reopens, let workspaceId = workspace.workspace?.id else {
            return
        }
        notePositions()
        let now = savedTabs(of: workspaceId)
        guard now != saved else {
            return
        }
        saved = now
        settings.update { $0.openTabs.save(now.session, for: workspaceId) }
    }

    private func savedTabs(of workspaceId: String) -> SavedTabs {
        SavedTabs(
            workspaceId: workspaceId, session: TabSession(of: groups, positions: positions) { isSaved($0) })
    }

    /// The workspace goes: its tabs are saved, and nothing of them is left for the next one.
    func leave() {
        guard !workspace.folders.isEmpty else {
            return
        }
        saveNow()
        editors.left()
        let closed = all.map(\.path)
        saved = nil
        closedTabs = ClosedTabs()
        lastUsed = [:]
        positions = [:]
        isRestoring = false
        put(EditorGroups())
        tellClosed(closed)
    }

    // MARK: Opening again

    /// Opens the tabs this workspace had, unless something else happened first, and the ones with a text that was kept.
    /// Files that are gone or outside of it are left out without a word. When the core does not answer only kept texts
    /// open, and what is saved stays.
    private func restore(in session: Int) async {
        let before = changes
        await settingsRead()
        guard session == workspace.session, let workspaceId = workspace.workspace?.id else {
            return
        }
        let known = settings.state.openTabs[workspaceId]
        let kept = await editors.kept(workspaceId, known?.paths ?? [])
        guard session == workspace.session, before == changes,
            let last = TabSession.withKept(known, kept, reopensAll: reopens)
        else {
            return
        }
        // A text that was kept is there, whatever the disk has.
        let keptKeys = Set(kept.map { PathKey($0) })
        let paths = last.paths
        let isThere = await exist(paths) ?? []
        let exists = paths.indices.map { index in
            keptKeys.contains(PathKey(paths[index])) || (isThere.indices.contains(index) && isThere[index])
        }
        guard session == workspace.session, before == changes else {
            return
        }
        let folders = workspace.folders
        let left = last.restorable(exists: exists) { tabPath in
            keptKeys.contains(PathKey(tabPath)) || WorkspacePaths.folder(for: tabPath, in: folders) != nil
        }
        guard !left.isEmpty else {
            return
        }
        // One group until part 18.
        let group = left.merged
        // Their order stands for their use, and the one that shows was used last.
        for tab in group.tabs {
            use(tab.path)
            positions[PathKey(tab.path)] = tab.position
        }
        var next = EditorGroups()
        next.change(nil) { strip in
            strip.tabs = group.tabs.map {
                EditorTab(
                    path: $0.path, isPreview: $0.isPreview, isDirty: keptKeys.contains(PathKey($0.path)),
                    isPinned: $0.isPinned)
            }
            strip.active = group.active
            strip.putPinnedFirst()
        }
        if let active = group.active {
            use(active)
        }
        next.apply(limit: limit, lastUsed: lastUsed, kept: nil)
        put(next)
        if workspace.workspace?.id == workspaceId {
            // As they are now they are what is saved, also when it had more groups or files that are gone.
            saved = savedTabs(of: workspaceId)
        } else {
            saveSoon()
        }
    }
}
