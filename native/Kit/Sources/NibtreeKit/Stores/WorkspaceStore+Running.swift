/// What to read again after work on a repository.
public enum RefreshScope: Sendable {
    case nothing
    /// It only touches the index or files.
    case status
    /// The branches too.
    case everything
}

extension WorkspaceStore {
    /// The label of the work that runs, "Pushing" for example: of several, the one that began last. Buttons that start
    /// more are off meanwhile, as in the current app; nothing waits in a queue.
    public var busy: String? { running.last?.label }

    /// The only door for work that changes a repository, the active one unless `repoRoot` names another. It shows as
    /// busy, an error is told with the title `failure` or "<label> failed", `success` says what to tell when it went
    /// well, and the repository is read once more in the end, also after an error. Nil without a result.
    @discardableResult
    public func run<Result: Sendable>(
        _ label: String, in repoRoot: String? = nil, refresh: RefreshScope = .everything, failure: String? = nil,
        success: (Result) -> WorkspaceNote? = { _ in nil },
        _ work: @MainActor (_ repoPath: String) async throws -> Result
    ) async -> Result? {
        guard let repoPath = repoRoot ?? activeRepository?.root else {
            return nil
        }
        runs += 1
        let id = runs
        running.append(RunningWork(id: id, label: label))
        let result: Result?
        do {
            let value = try await work(repoPath)
            result = value
            resolve(.action(label))
            if let note = success(value) {
                tell(WorkspaceNote(note.kind, note.title, detail: note.detail, source: name(of: repoPath)))
            }
        } catch {
            result = nil
            report(.action(label), title: failure ?? "\(label) failed", error, in: name(of: repoPath))
        }
        running.removeAll { $0.id == id }
        if refresh != .nothing {
            // Git may move HEAD or the index without a watcher, or before its event.
            treeChanged([repoPath])
            listingVersion += 1
            await refreshRepository(repoPath, refs: refresh == .everything)
        }
        return result
    }

    /// `run` for work that may stop on conflicts: that is no error, and its repository becomes the active one. The list
    /// of conflicts opens here in part 39.
    @discardableResult
    public func runOp(
        _ label: String, in repoRoot: String? = nil, failure: String? = nil,
        success: (OpOutcome) -> WorkspaceNote? = { _ in nil },
        _ work: @MainActor (_ repoPath: String) async throws -> OpOutcome
    ) async -> OpOutcome? {
        guard let repoPath = repoRoot ?? activeRepository?.root else {
            return nil
        }
        guard let outcome = await run(label, in: repoPath, failure: failure, work) else {
            return nil
        }
        let source = name(of: repoPath)
        if outcome.conflicts {
            tell(
                WorkspaceNote(
                    .info, "\(label) stopped with conflicts", detail: "Resolve them to continue.", source: source))
            await setActiveRepository(root: repoPath)
        } else if let note = success(outcome) {
            tell(WorkspaceNote(note.kind, note.title, detail: note.detail, source: source))
        }
        return outcome
    }

    /// Reads one repository again after a change: its status, and with `refs` the branches when it is the active one.
    func refreshRepository(_ repoRoot: String, refs: Bool) async {
        guard repositories.contains(where: { $0.root == repoRoot }) else {
            return
        }
        async let status: Void = readStatus(of: repoRoot)
        if refs, repoRoot == activeRepository?.root {
            await readRefs()
        }
        await status
    }

    /// HEAD, the index, entries or attributes of these may be others now.
    func treeChanged(_ repoRoots: [String]) {
        guard !repoRoots.isEmpty else {
            return
        }
        // In one step, for whoever follows it.
        treeVersions.merge(repoRoots.map { ($0, 1) }, uniquingKeysWith: +)
    }

    /// `git init` in a folder, whose repository becomes the active one.
    public func initializeRepository(in folderPath: String) async {
        do {
            let created = try await client.initRepository(folderPath: folderPath)
            resolve(.action(Self.initializing))
            await refresh()
            await setActiveRepository(root: created.root)
            tell(WorkspaceNote(.success, "Initialized a repository in \(created.name)"))
        } catch {
            report(.action(Self.initializing), title: "Could not initialize repository", error)
        }
    }

    private static var initializing: String { "Initialize Repository" }

    private func name(of repoRoot: String) -> String? {
        repositories.first { $0.root == repoRoot }?.name
    }
}

/// Work that has not ended yet.
struct RunningWork: Sendable {
    let id: Int
    let label: String
}
