extension WorkspaceStore {
    /// Opens one folder in place of the workspace.
    @discardableResult
    public func open(folderPath: String) async -> Bool {
        await open(folderPaths: [folderPath])
    }

    /// Opens folders together in place of the workspace, and returns when every status is read. A folder that cannot be
    /// opened is told and left out; without any, what was open stays. `isOwn` is for what this window had before: it
    /// does not look for another window that shows the same. True when something opened.
    @discardableResult
    public func open(folderPaths: [String], workspaceFile: String? = nil, isOwn: Bool = false) async -> Bool {
        await open(
            folderPaths: folderPaths, workspaceFile: workspaceFile, missing: [], isOwn: isOwn, as: beginOpening())
    }

    /// Opens something recent.
    @discardableResult
    public func open(_ content: WindowContent) async -> Bool {
        if let filePath = content.workspaceFile {
            return await openWorkspaceFile(filePath: filePath)
        }
        return await open(folderPaths: content.folderPaths)
    }

    /// The number of a new opening, which ends the one before.
    func beginOpening() -> Int {
        openings += 1
        openingCard = nil
        forgetOpenings()
        return openings
    }

    /// Only the last opening asked for goes to its end: `opening` is its number.
    func open(
        folderPaths: [String], workspaceFile: String?, missing: [String], isOwn: Bool, as opening: Int
    ) async -> Bool {
        if !isOwn {
            let isFree = await mayOpen(WindowContent(folderPaths: folderPaths, workspaceFile: workspaceFile))
            guard isFree, opening == openings else {
                return false
            }
        }
        var found: [WorkspaceInfo] = []
        var failures: [WorkspaceProblem] = []
        for folderPath in folderPaths {
            openingCard = OpeningProgress.opening(folderPaths: folderPaths, at: folderPath)
            do {
                let workspace = try await client.openWorkspace(folderPath: folderPath)
                if !found.contains(where: { $0.root == workspace.root }) {
                    found.append(workspace)
                }
            } catch {
                if !(error is CancellationError) {
                    failures.append(Self.openingProblem(folderPath, Self.message(error)))
                }
            }
            // Another folder was asked for meanwhile, or the window closed.
            guard opening == openings else {
                return false
            }
        }
        openingCard = nil
        if !missing.isEmpty {
            failures.append(Self.missingProblem(missing))
        }
        guard !found.isEmpty else {
            for failure in failures {
                report(failure)
            }
            return false
        }
        if !folders.isEmpty {
            // Edits in the workspace that is open now.
            guard await tabs.mayLeave(), opening == openings else {
                return false
            }
        }
        await show(found, workspaceFile: workspaceFile, problems: failures)
        return true
    }

    static func openingProblem(_ path: String, _ message: String) -> WorkspaceProblem {
        let failure = OpeningProgress.failure(folderPaths: [path], message: message)
        return WorkspaceProblem(source: .opening(path: path), title: failure.title, detail: failure.detail)
    }

    private func show(
        _ found: [WorkspaceInfo], workspaceFile file: String?, problems failures: [WorkspaceProblem]
    ) async {
        let previous = folders
        clear()
        let session = self.session
        folders = found.map { WorkspaceFolder($0) }
        workspaceFile = file
        repositories = OpenWorkspace.union(found.map(\.repos))
        pickActive()
        for failure in failures {
            report(failure)
        }
        foldersChanged(.opened)
        // Before the first read, so that no change after it is missed.
        listen()
        await watch(folders)
        await unwatch(previous)
        if session == self.session {
            await readEverything(counting: true)
        }
    }

    /// Adds a folder to the workspace; without one it opens it.
    public func addFolder(folderPath: String) async {
        guard !folders.isEmpty else {
            await open(folderPath: folderPath)
            return
        }
        let session = self.session
        let card = OpeningProgress.adding(folderPath: folderPath)
        openingCard = card
        defer {
            // Not the one of a folder that opens by now.
            if openingCard == card {
                openingCard = nil
            }
        }
        let added: WorkspaceInfo
        do {
            added = try await client.openWorkspace(folderPath: folderPath)
        } catch {
            if session == self.session {
                report(.adding, title: "Could not add folder", error)
            }
            return
        }
        // The workspace it was for is gone.
        guard session == self.session else {
            return
        }
        openingCard = nil
        resolve(.adding)
        guard !folders.contains(where: { $0.root == added.root }) else {
            tell(WorkspaceNote(.info, "\(added.name) is already in the workspace"))
            return
        }
        let folder = WorkspaceFolder(added)
        folders.append(folder)
        repositories = OpenWorkspace.union([repositories, added.repos])
        if activeRepository == nil {
            pickActive()
        }
        foldersChanged(.changed)
        await watch([folder])
        await writeLinkedFile()
        await read(added.repos.map(\.root))
        if session == self.session {
            tell(WorkspaceNote(.success, "Added \(added.name) to the workspace"))
        }
    }

    /// Takes a folder out of the workspace. The last one closes it.
    public func removeFolder(root folderRoot: String) async {
        guard folders.contains(where: { $0.root == folderRoot }) else {
            return
        }
        let session = self.session
        if folders.count > 1 {
            guard await tabs.mayRemove(folderRoot) else {
                return
            }
        }
        // Someone may have taken it out meanwhile, or closed the workspace.
        guard session == self.session, let folder = folders.first(where: { $0.root == folderRoot }) else {
            return
        }
        guard folders.count > 1 else {
            await leaveWorkspace()
            return
        }
        folders.removeAll { $0.root == folderRoot }
        // A repository around two folders stays with the other one.
        let kept = Set(folders.flatMap(\.repositoryRoots))
        let isActiveGone = take(repositories.filter { kept.contains($0.root) })
        foldersChanged(.changed)
        await unwatch([folder])
        await writeLinkedFile()
        if isActiveGone {
            await readRefs()
        }
    }

    /// Close Folder, or Close Workspace, which asks first when edits would be lost: false when it stays.
    @discardableResult
    public func leaveWorkspace() async -> Bool {
        let session = self.session
        guard await tabs.mayLeave(), session == self.session else {
            return false
        }
        closeWorkspace()
        return true
    }

    /// The same without asking: the next start shows the welcome screen.
    public func closeWorkspace() {
        close()
        foldersChanged(.changed)
    }
}
