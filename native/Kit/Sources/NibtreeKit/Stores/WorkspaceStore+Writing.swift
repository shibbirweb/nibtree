extension WorkspaceStore {
    /// The next number of `clock`.
    func tick() -> Int {
        clock += 1
        return clock
    }

    /// The app wrote these files itself. The watcher normally tells of it, and everything is read once by that. What it
    /// did not tell of after a moment (no watcher, or files that git ignores) is read then.
    func filesWritten(_ filePaths: [String]) {
        let repoRoots = Set(filePaths.compactMap { WorkspacePaths.repository(for: $0, in: repositories)?.root })
            .sorted()
        let (session, writtenAt) = (self.session, tick())
        Task { [weak self, writeDelay] in
            try? await Task.sleep(for: writeDelay)
            guard let self, session == self.session else {
                return
            }
            let plan = RefreshPlan.writeFallback(
                writtenAt: writtenAt, repoRoots: repoRoots, statusReadAt: { self.statusReadAt[$0] ?? 0 },
                watcherEventAt: watcherEventAt)
            if plan.files {
                listingVersion += 1
            }
            // A write may have added a `.gitattributes`.
            treeChanged(plan.statusOf)
            for repoRoot in plan.statusOf {
                await readStatus(of: repoRoot)
            }
        }
    }
}
