import Foundation

extension WorkspaceStore {
    /// A window that becomes active looks whether its folders and repositories are still there. The watcher may
    /// not tell of each one that goes, a disk that is unplugged for example.
    public func windowBecameActive() async {
        let isThere = { (path: String) in FileManager.default.fileExists(atPath: path) }
        let isGone = !folders.allSatisfy { isThere($0.root) }
        let wasGone = problems.contains { $0.source == .scanning }
        guard isGone || wasGone || !repositories.allSatisfy({ isThere($0.root) }) else {
            return
        }
        if wasGone, !isGone {
            // The old watcher went with the folder.
            await watch(folders)
        }
        await refresh()
    }

    /// Hears the window's events, until the store or the window closes.
    func listen() {
        guard listening == nil else {
            return
        }
        let events = client.events(for: windowLabel)
        listening = Task { [weak self] in
            for await event in events {
                self?.receive(event)
            }
        }
    }

    /// Watches these folders, instead of what was watched there before.
    func watch(_ watched: [WorkspaceFolder]) async {
        let session = self.session
        var isWatching = true
        for folder in watched where folders.contains(where: { $0.root == folder.root }) {
            do {
                try await client.watchWorkspace(
                    workspaceRoot: folder.root, repoRoots: folder.repositoryRoots, window: windowLabel)
            } catch {
                isWatching = false
                if session == self.session {
                    report(.watching, title: "File watching is unavailable for \(folder.name)", error)
                }
            }
        }
        if isWatching, session == self.session, watched.count == folders.count {
            resolve(.watching)
        }
    }

    /// Stops watching folders that were closed. One that is open again keeps its new watcher.
    func unwatch(_ closed: [WorkspaceFolder]) async {
        for folder in closed where !folders.contains(where: { $0.root == folder.root }) {
            // It only frees the watcher: what it still reports is not heard anymore.
            try? await client.unwatchWorkspace(workspaceRoot: folder.root, window: windowLabel)
        }
    }

    private func receive(_ event: CoreEvent) {
        let watched = [RepoChangedEvent.name, WorkspaceChangedEvent.name, OpenFilesChangedEvent.name]
        if watched.contains(event.name) {
            watcherEventAt = tick()
        }
        do {
            switch event.name {
            case RepoChangedEvent.name:
                repositoryChanged(try event.payload(as: RepoChangedEvent.self))
            case WorkspaceChangedEvent.name:
                workspaceChanged(try event.payload(as: WorkspaceChangedEvent.self))
            case OpenFilesChangedEvent.name:
                tabs.touched(.files(try event.payload(as: OpenFilesChangedEvent.self).filePaths))
            default:
                break
            }
        } catch {
            report(.events, title: "Could not follow a change on disk", error)
        }
    }

    private func repositoryChanged(_ event: RepoChangedEvent) {
        guard repositories.contains(where: { $0.root == event.repoPath }) else {
            return
        }
        if RefreshPlan.treeChanged(event) {
            treeChanged([event.repoPath])
        }
        if event.workTree || event.index || event.refs {
            tabs.touched(.repository(root: event.repoPath))
        }
        let plan = RefreshPlan.repository(event)
        if plan.status {
            Task {
                await readStatus(of: event.repoPath)
            }
        }
        if plan.refs, event.repoPath == activeRepository?.root {
            Task {
                await readRefs()
            }
        }
    }

    private func workspaceChanged(_ event: WorkspaceChangedEvent) {
        let isOpen = folders.contains { $0.root == event.workspaceRoot }
        let plan = RefreshPlan.workspace(event)
        if isOpen, plan.listing {
            listingVersion += 1
        }
        if isOpen, plan.looseFiles {
            tabs.touched(.folder(root: event.workspaceRoot))
        }
        guard isOpen, plan.rescan else {
            return
        }
        nextScan?.cancel()
        nextScan = Task { [weak self, scanDelay] in
            try? await Task.sleep(for: scanDelay)
            guard !Task.isCancelled, let self else {
                return
            }
            // From here on it goes to its end: only the wait begins again with the next event.
            nextScan = nil
            let known = Set(repositories.map(\.root))
            guard await findRepositories() else {
                return
            }
            let added = repositories.filter { !known.contains($0.root) }
            if let first = added.first {
                let title = added.count == 1
                    ? "Found repository \(first.name)" : "Found \(added.count) new repositories"
                tell(WorkspaceNote(.info, title))
            }
            await readEverything()
        }
    }
}
