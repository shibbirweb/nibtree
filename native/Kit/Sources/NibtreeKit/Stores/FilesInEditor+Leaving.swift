/// What happens to texts that are not saved when their window, folder or app goes, and when they come back.
extension FilesInEditor {
    /// Something would be lost if the window went now, or is still on its way to the disk.
    public var mustFinish: Bool {
        unsaved.isBusy || tabs.all.contains(where: \.isDirty) || files.values.contains(where: \.isSaving)
    }

    /// The files whose text on disk is not the one here, or that are written right now. Nobody else may write them.
    public var unsavedPaths: [String] {
        let open = files.values.filter { $0.isDirty || $0.isSaving }.map(\.path)
        let others = tabs.all.filter { $0.isDirty && TabKind.isFile($0.path) }.map(\.path)
        return Set((open + others).map { PathKey($0) }).map(\.path)
    }

    /// Leaving asks a question, unless a text cannot be kept.
    public var asksBeforeLeaving: Bool { !remembers && tabs.all.contains(where: \.isDirty) }

    /// The window, the folder or the app goes: true when nothing is lost by that, or someone agreed to it. With
    /// Remember unsaved changes every text is kept, and only one that cannot be is asked about.
    public func mayLeave(_ action: String) async -> Bool {
        isDiscarding = false
        if remembers, await keepAll() {
            return true
        }
        let session = workspace.session
        _ = await SaveQueue.whenIdle(step: .milliseconds(20), limit: leaveLimit) {
            files.values.contains(where: \.isSaving)
        }
        let dirty = tabs.all.filter { $0.isDirty && !(remembers && unsaved.isKept($0.path)) }
        guard await tabs.confirmDiscard(dirty, action), session == workspace.session else {
            return false
        }
        isDiscarding = !dirty.isEmpty
        unsaved.discard(dirty.map(\.path))
        await TimeLimit.wait(keepLimit, for: Task { [unsaved] in await unsaved.flush() })
        return true
    }

    /// Writes every text that is not saved to where the next start finds it: true when all of them are there.
    @discardableResult
    public func keepAll() async -> Bool {
        guard remembers else {
            return !tabs.all.contains(where: \.isDirty)
        }
        _ = await SaveQueue.whenIdle(step: .milliseconds(20), limit: leaveLimit) {
            files.values.contains(where: \.isSaving)
        }
        for tab in tabs.all where tab.isDirty && !unsaved.isKept(tab.path) {
            keep(tab.path)
        }
        await TimeLimit.wait(keepLimit, for: Task { [unsaved] in await unsaved.flush() })
        return tabs.all.allSatisfy { !$0.isDirty || unsaved.isKept($0.path) }
    }

    private func keep(_ tabPath: String) {
        // Without a text here nothing changed it since it was kept.
        if let file = file(at: tabPath), file.editor.text != nil {
            file.keep()
        } else if let text = untitled(at: tabPath)?.editor.text {
            unsaved.schedule(tabPath) { text.text }
        }
    }

    /// The workspace goes now. What was typed since `mayLeave` is kept too.
    func left() {
        if remembers, !isDiscarding {
            for tab in tabs.all where tab.isDirty && !unsaved.isKept(tab.path) {
                keep(tab.path)
                unsaved.writeNow(tab.path)
            }
        }
        isDiscarding = false
        closeAll()
    }

    /// The workspace is another one with a folder more or less, or with a file: its Untitled texts belong to that one.
    func workspaceRenamed(_ workspaceId: String) {
        let open = tabs.all.map(\.path).filter { TabKind(of: $0) == .untitled }
        unsaved.move(to: workspaceId, open) { [weak self] tabPath in self?.editor(of: tabPath)?.text?.text }
    }

    /// The tabs with a kept text that belong to a workspace: Untitled ones of its own, and files in its folders. A file
    /// that is gone gives its text to a new Untitled tab, so that it is not lost.
    func keptTabs(of workspaceId: String, known: [String]) async -> [String] {
        let knownKeys = Set(known.map { PathKey($0) })
        let listed = await unsaved.listed().filter { meta in
            TabKind(of: meta.tabPath) == .untitled
                ? meta.workspaceId == workspaceId || knownKeys.contains(PathKey(meta.tabPath))
                : host.folder(of: meta.tabPath) != nil
        }.map(\.tabPath)
        let paths = listed.filter { TabKind.isFile($0) }
        guard !paths.isEmpty else {
            return listed
        }
        // Without an answer they count as there: the tab then says what is wrong.
        let exists = await tabs.exist(paths) ?? paths.map { _ in true }
        let gone = Set(zip(paths, exists).filter { !$1 }.map { PathKey($0.0) })
        var kept: [String] = []
        for tabPath in listed {
            if !gone.contains(PathKey(tabPath)) {
                kept.append(tabPath)
            } else if let moved = await unsaved.moveToUntitled(tabPath, newPath: UntitledTab.newPath()) {
                kept.append(moved)
            }
        }
        return kept
    }
}
