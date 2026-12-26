/// A close that waits for an answer.
struct PendingClose: Hashable {
    let tabPaths: Set<PathKey>
    let groupId: Int?
}

/// Closing tabs, with the question about edits that are not saved, and opening them again.
extension TabsStore {
    /// Closes tabs of one group, or of every group. It asks first when that throws edits away: false when they stay.
    @discardableResult
    public func close(_ tabPaths: [String], in groupId: Int? = nil) async -> Bool {
        guard let closing = await agreed(toClose: tabPaths, in: groupId) else {
            return false
        }
        var next = groups
        next.change(groupId) { $0.close(closing) }
        if next != groups {
            apply(next)
        }
        return true
    }

    /// Close Group, with all of its tabs, the pinned ones too: true when it is gone. The keyboard goes to the next one.
    @discardableResult
    public func closeGroup(_ groupId: Int) async -> Bool {
        guard groups.groups.count > 1, let tabs = groups[groupId]?.tabs,
            let closing = await agreed(toClose: tabs.map(\.path), in: groupId)
        else {
            return false
        }
        var next = groups
        let mayClose = Set(closing.map { PathKey($0) })
        if next[groupId]?.tabs.allSatisfy({ mayClose.contains($0.key) }) == true {
            next.close(group: groupId)
        } else {
            // One came, or got edits, while the question was open.
            next.change(groupId) { $0.close(closing) }
        }
        if next != groups {
            apply(next)
        }
        return groups[groupId] == nil
    }

    /// The ones of these tabs that may close, after the question about edits that would be lost; nil when they stay.
    private func agreed(toClose tabPaths: [String], in groupId: Int?) async -> [String]? {
        var closing = tabPaths
        let unsaved = closed(by: closing, in: groupId).filter(\.isDirty)
        if !unsaved.isEmpty {
            let pending = PendingClose(tabPaths: Set(tabPaths.map { PathKey($0) }), groupId: groupId)
            guard asking.insert(pending).inserted else {
                return nil
            }
            defer { asking.remove(pending) }
            let session = workspace.session
            let action = unsaved.count == 1 ? "Close it" : "Close them"
            guard await confirmDiscard(unsaved, action), session == workspace.session else {
                return nil
            }
            // The tabs may be others by now. One that got its edits meanwhile was not asked about, so it stays.
            let known = Set(unsaved.map(\.key))
            let edited = Set(
                closed(by: tabPaths, in: groupId).filter { $0.isDirty && !known.contains($0.key) }.map(\.key))
            closing = tabPaths.filter { !edited.contains(PathKey($0)) }
        }
        return closing
    }

    /// The tabs that would be open nowhere after this.
    private func closed(by tabPaths: [String], in groupId: Int?) -> [EditorTab] {
        var next = groups
        next.change(groupId) { $0.close(tabPaths) }
        return groups.closed(in: next)
    }

    /// Close Tab: the one on the screen. Without one nothing happens, the window stays.
    public func closeShown() async {
        if let shown {
            await close([shown], in: groups.focused.id)
        }
    }

    public func closeOthers(than tabPath: String, in groupId: Int) async {
        await close(groups[groupId]?.strip.others(than: tabPath) ?? [], in: groupId)
    }

    public func closeRight(of tabPath: String, in groupId: Int) async {
        await close(groups[groupId]?.strip.right(of: tabPath) ?? [], in: groupId)
    }

    public func closeAll(in groupId: Int) async {
        await close(groups[groupId]?.strip.unpinned ?? [], in: groupId)
    }

    /// A folder leaves the workspace, and what belongs to it closes: true when it may go. What lies in another folder
    /// of the workspace too stays.
    func close(with folderRoot: String) async -> Bool {
        let others = workspace.folders.map(\.root).filter { !WorkspacePaths.isSame($0, folderRoot) }
        let closing = all.map(\.path).filter { tabPath in
            TabKind.closes(tabPath, with: folderRoot) && !others.contains { TabKind.closes(tabPath, with: $0) }
        }
        return await close(closing)
    }

    // MARK: Reopen Closed Tab

    /// Opens the tab again that closed last and still can: at its old place, as one that stays.
    @discardableResult
    public func reopenClosed() async -> Bool {
        guard !workspace.folders.isEmpty, closedCount > 0 else {
            return false
        }
        let session = workspace.session
        let files = closedTabs.tabs.map(\.path).filter { TabKind.isFile($0) }
        // Without an answer they are tried: the tab then says what is wrong.
        let exists = await exist(files) ?? files.map { _ in true }
        guard session == workspace.session else {
            return false
        }
        let gone = Set(zip(files, exists).filter { !$1 }.map { PathKey($0.0) })
        let open = Set(all.map(\.key))
        let folders = workspace.folders.map(\.root)
        var stack = closedTabs
        let found = stack.pop { tab in
            let key = PathKey(tab.path)
            return !open.contains(key) && !gone.contains(key)
                && folders.contains { TabKind.closes(tab.path, with: $0) }
        }
        closedTabs = stack
        guard let tab = found else {
            workspace.tell(WorkspaceNote(.info, "No closed tab to reopen"))
            return false
        }
        positions[PathKey(tab.path)] = tab.position
        var next = groups
        let group = next.groups.indices.contains(tab.side) ? next.groups[tab.side] : next.focused
        next.change(group.id) { $0.reopen(tab) }
        next.focus(group.id)
        next.apply(limit: limit, lastUsed: lastUsed, kept: tab.path)
        apply(next)
        return true
    }

    /// Whether a file is not there any more. Without an answer it counts as there.
    public func isGone(_ filePath: String) async -> Bool {
        await exist([filePath]) == [false]
    }

    /// Whether each of these files is there, in their order; nil when the core did not answer.
    func exist(_ filePaths: [String]) async -> [Bool]? {
        let roots = workspace.folders.map(\.root)
        var answers: [Bool] = []
        for start in stride(from: 0, to: filePaths.count, by: CoreClient.mostExistChecks) {
            let part = Array(filePaths[start...].prefix(CoreClient.mostExistChecks))
            guard let found = try? await workspace.client.filesExist(workspaceRoots: roots, filePaths: part) else {
                return nil
            }
            answers += found
        }
        return answers
    }
}
