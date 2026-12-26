/// How the Files panel reads its folders.
extension FilesStore {
    /// Reads the folders again that show now. The core reads only those that changed.
    public func refresh() async {
        await load(tree.shownFolders(roots: roots))
    }

    /// Lists folders with one call for each workspace folder, and takes all answers in one step. When it returns, each
    /// folder shows this answer or a newer one, also while a later read of it is on its way: an operation goes on with
    /// the rows then.
    func load(_ dirPaths: [String]) async {
        let folders = workspace.folders
        let groups = FolderListings.groups(dirPaths) { WorkspacePaths.folder(for: $0, in: folders)?.root }
        guard isShown, !groups.isEmpty else {
            return
        }
        var sent: [PathKey: Int] = [:]
        for dirPath in groups.flatMap(\.dirPaths) {
            requestCount += 1
            requests[PathKey(dirPath)] = requestCount
            sent[PathKey(dirPath)] = requestCount
        }
        let round = self.round
        loadsRunning += 1
        let (client, repoRoots) = (workspace.client, workspace.repositories.map(\.root))
        let answers = await withTaskGroup(of: FolderAnswer.self) { calls in
            for group in groups {
                let known = FolderListings.known(in: group, stamps: stamps, children: tree.children)
                calls.addTask {
                    await FilesStore.list(group, repoRoots: repoRoots, known: known, client: client)
                }
            }
            var answers: [FolderAnswer] = []
            for await answer in calls {
                answers.append(answer)
            }
            return answers
        }
        loadsRunning -= 1
        // The panel was hidden meanwhile, and forgot what it read.
        if round == self.round {
            take(answers, sent: sent)
        }
        if loadsRunning == 0 {
            answered = [:]
        }
    }

    private nonisolated static func list(
        _ group: FolderListings.Group, repoRoots: [String], known: [String: String], client: CoreClient
    ) async -> FolderAnswer {
        var answer = FolderAnswer(root: group.root, dirPaths: group.dirPaths)
        do {
            answer.listings = try await client.listDirectories(
                rootPath: group.root, dirPaths: group.dirPaths.map { WorkspacePaths.relative(to: group.root, $0) },
                repoRoots: repoRoots, known: known)
        } catch {
            answer.error = (error as? CoreError)?.message ?? "\(error)"
        }
        return answer
    }

    private func take(_ answers: [FolderAnswer], sent: [PathKey: Int]) {
        let roots = Set(self.roots.map { PathKey($0) })
        var current: Set<PathKey> = []
        for (key, request) in sent where request > answered[key] ?? 0 {
            answered[key] = request
            if requests[key] == request {
                requests[key] = nil
            }
            // Closed meanwhile, or its workspace folder is: nobody would drop it later.
            if roots.contains(key) || tree.expanded.contains(key) {
                current.insert(key)
            }
        }
        var next = tree
        if next.apply(answers, stamps: &stamps, isCurrent: { current.contains(PathKey($0)) }) {
            change { $0 = next }
        }
    }
}
