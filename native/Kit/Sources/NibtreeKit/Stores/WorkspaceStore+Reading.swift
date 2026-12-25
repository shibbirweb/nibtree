extension WorkspaceStore {
    /// The status of every repository, a few at once, and the branches of the active one.
    func readEverything(counting: Bool = false) async {
        let (session, roots) = (self.session, repositories.map(\.root))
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

    /// Looks for the repositories of the open folders. True when they are others than before; those are not read yet.
    @discardableResult
    func findRepositories() async -> Bool {
        scans += 1
        let (session, scan) = (self.session, scans)
        do {
            var found: [RepoInfo] = []
            for folder in folders {
                found += try await client.discoverRepositories(workspaceRoot: folder.root)
            }
            guard session == self.session, scan == scans else {
                return false
            }
            resolve(.scanning)
            guard found != repositories else {
                return false
            }
            take(found)
            await watch()
            return session == self.session
        } catch {
            if session == self.session, scan == scans {
                report(.scanning, title: "Could not scan for repositories", error)
            }
            return false
        }
    }

    /// The repositories as a scan found them: what is known of the ones that went away goes too.
    private func take(_ found: [RepoInfo]) {
        let roots = Set(found.map(\.root))
        repositories = found
        statuses = statuses.filter { roots.contains($0.key) }
        statusHashes = statusHashes.filter { roots.contains($0.key) }
        problems.removeAll { problem in
            if case .status(let repoRoot) = problem.source {
                return !roots.contains(repoRoot)
            }
            return false
        }
        if let active = found.first(where: { $0.root == activeRepository?.root }) {
            activeRepository = active
        } else {
            resolve(.branches)
            pickActive()
        }
    }

    private func isOpen(_ repoRoot: String, in session: Int) -> Bool {
        session == self.session && repositories.contains { $0.root == repoRoot }
    }
}
