extension WorkspaceStore {
    /// The status of every repository, a few at once, and the branches of the active one.
    func readEverything(counting: Bool = false) async {
        await read(repositories.map(\.root), counting: counting)
    }

    /// The same for some of them.
    func read(_ roots: [String], counting: Bool = false) async {
        let session = self.session
        if counting, !roots.isEmpty {
            loadingChanges = LoadingChanges(done: 0, total: roots.count)
        }
        async let branches: Void = readRefs()
        await withTaskGroup(of: Void.self) { group in
            for repoRoot in roots {
                group.addTask {
                    await self.readStatus(of: repoRoot)
                }
            }
            var done = 0
            for await _ in group {
                done += 1
                if counting, session == self.session {
                    loadingChanges = LoadingChanges(done: done, total: roots.count)
                }
            }
        }
        await branches
        if counting, session == self.session {
            loadingChanges = nil
        }
    }

    func readStatus(of repoRoot: String) async {
        let session = self.session
        await reads.run("status \(repoRoot)") { [self] in
            await slots.enter()
            defer { slots.leave() }
            guard isOpen(repoRoot, in: session) else {
                return
            }
            statusReadAt[repoRoot] = tick()
            // Only a status still held may be answered with "unchanged".
            let knownHash = statuses[repoRoot] == nil ? nil : statusHashes[repoRoot]
            do {
                let snapshot = try await client.getStatus(repoPath: repoRoot, knownHash: knownHash)
                guard isOpen(repoRoot, in: session) else {
                    return
                }
                if let status = snapshot.status {
                    statusHashes[repoRoot] = snapshot.hash
                    statuses[repoRoot] = status
                }
                resolve(.status(repoRoot: repoRoot))
            } catch {
                if isOpen(repoRoot, in: session) {
                    report(.status(repoRoot: repoRoot), title: "Could not read status", error)
                }
            }
        }
    }

    /// The branches, tags and remotes of the active repository.
    func readRefs() async {
        let session = self.session
        await reads.run("refs") { [self] in
            guard session == self.session, let repoRoot = activeRepository?.root else {
                return
            }
            do {
                let found = try await client.getRefs(repoPath: repoRoot)
                if session == self.session, repoRoot == activeRepository?.root {
                    refs = found
                    resolve(.branches)
                }
            } catch {
                if session == self.session, repoRoot == activeRepository?.root {
                    report(.branches, title: "Could not read branches", error)
                }
            }
        }
    }

    /// Looks for the repositories of the open folders. True when a folder has others than before, which are not read
    /// yet.
    @discardableResult
    func findRepositories() async -> Bool {
        scans += 1
        let (session, scan) = (self.session, scans)
        do {
            var lists: [String: [RepoInfo]] = [:]
            // A folder may come or go meanwhile, so it looks at them anew after each one.
            while let folder = folders.first(where: { lists[$0.root] == nil }) {
                lists[folder.root] = try await client.discoverRepositories(workspaceRoot: folder.root)
                guard session == self.session, scan == scans else {
                    return false
                }
            }
            resolve(.scanning)
            let scanned = folders.map { folder in
                WorkspaceFolder(
                    root: folder.root, name: folder.name,
                    repositoryRoots: (lists[folder.root] ?? []).map(\.root))
            }
            let found = OpenWorkspace.union(folders.map { lists[$0.root] ?? [] })
            guard scanned != folders || found != repositories else {
                return false
            }
            folders = scanned
            take(found)
            await watch(folders)
            return session == self.session
        } catch {
            if session == self.session, scan == scans {
                report(.scanning, title: "Could not scan for repositories", error)
            }
            return false
        }
    }

    /// Takes these as the repositories: what is known of the ones that went away goes too. True when another one is
    /// active now, whose branches are not read yet.
    @discardableResult
    func take(_ found: [RepoInfo]) -> Bool {
        let roots = Set(found.map(\.root))
        repositories = found
        statuses = statuses.filter { roots.contains($0.key) }
        statusHashes = statusHashes.filter { roots.contains($0.key) }
        treeVersions = treeVersions.filter { roots.contains($0.key) }
        let isGone = { (source: WorkspaceProblem.Source) in
            if case .status(let repoRoot) = source {
                return !roots.contains(repoRoot)
            }
            return false
        }
        problems.removeAll { isGone($0.source) }
        told = told.filter { !isGone($0) }
        if let active = found.first(where: { $0.root == activeRepository?.root }) {
            activeRepository = active
            return false
        }
        resolve(.branches)
        pickActive()
        return true
    }

    private func isOpen(_ repoRoot: String, in session: Int) -> Bool {
        session == self.session && repositories.contains { $0.root == repoRoot }
    }
}
