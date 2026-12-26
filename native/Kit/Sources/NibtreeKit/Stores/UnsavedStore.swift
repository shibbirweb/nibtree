import Observation

/// Remember unsaved changes (`src/lib/stores/unsavedText.svelte.ts`): the text of Untitled tabs and of files with edits
/// is written to the settings folder a moment after each edit, so that it is there again after the window closed.
/// Writes and removals of one tab run one after the other: an old write never brings back a text that was saved.
@MainActor
@Observable
public final class UnsavedStore {
    /// The titles of Untitled tabs, by their paths.
    public private(set) var titles: [String: String] = [:]

    private struct Waiting {
        let timer: Task<Void, Never>
        /// The text at the time it is written; nil when its editor is gone.
        let text: @MainActor () -> String?
    }

    /// The last of the works of a tab, by a number that grows.
    private struct Chain {
        let turn: Int
        let task: Task<Void, Never>
    }

    @ObservationIgnored var isOn: () -> Bool = { true }
    @ObservationIgnored var tell: (WorkspaceNote) -> Void = { _ in }
    private let client: CoreClient
    private let delay: Duration
    /// Whose tabs the window shows: a text is kept for its workspace.
    @ObservationIgnored private var workspaceId: String?
    /// The tabs with a text on disk, as far as this window knows.
    @ObservationIgnored private var kept: Set<PathKey> = []
    /// Of these the last write did not work.
    @ObservationIgnored private var failed: Set<PathKey> = []
    @ObservationIgnored private var waiting: [PathKey: Waiting] = [:]
    @ObservationIgnored private var chains: [PathKey: Chain] = [:]
    @ObservationIgnored private var turns = 0
    @ObservationIgnored private var listing: Task<[UnsavedMeta], Never>?
    @ObservationIgnored private var hasWarned = false

    init(client: CoreClient, delay: Duration = .milliseconds(500)) {
        self.client = client
        self.delay = delay
    }

    // MARK: The workspace

    /// Another workspace opened: looks for what it has kept.
    func open(_ workspaceId: String) {
        close()
        self.workspaceId = workspaceId
        // It may be the same one again, whose last texts are still on their way.
        let writes = chains.values.map(\.task)
        listing = Task { [weak self, client] in
            for write in writes {
                await write.value
            }
            let found = (try? await client.unsavedList()) ?? []
            if self?.workspaceId == workspaceId {
                self?.kept.formUnion(found.map { PathKey($0.tabPath) })
            }
            return found
        }
    }

    /// The workspace goes. What was given to `writeNow` is still written.
    func close() {
        for one in waiting.values {
            one.timer.cancel()
        }
        (workspaceId, listing) = (nil, nil)
        (waiting, kept, failed, titles) = ([:], [], [], [:])
    }

    /// What is kept, the oldest first, once that is known.
    func listed() async -> [UnsavedMeta] {
        await listing?.value ?? []
    }

    /// The workspace has another id: the texts of these Untitled tabs are kept for that one from now on.
    func move(to workspaceId: String, _ tabPaths: [String], text: @escaping @MainActor (String) -> String?) {
        self.workspaceId = workspaceId
        for tabPath in tabPaths where kept.contains(PathKey(tabPath)) {
            enqueue(PathKey(tabPath)) { [client] in
                var now = text(tabPath)
                if now == nil {
                    now = try await client.unsavedRead(tabPath: tabPath)?.text
                }
                if let now {
                    try await client.unsavedWrite(tabPath: tabPath, workspaceId: workspaceId, text: now)
                }
            }
        }
    }

    // MARK: Reading

    /// The text kept for a tab; nil when there is none.
    func text(of tabPath: String) async -> String? {
        _ = await listed()
        guard kept.contains(PathKey(tabPath)) else {
            return nil
        }
        await chains[PathKey(tabPath)]?.task.value
        return (try? await client.unsavedRead(tabPath: tabPath))?.text
    }

    /// A file with a kept text is gone: the text goes to a new Untitled tab, whose path this gives.
    func moveToUntitled(_ filePath: String, newPath: String) async -> String? {
        guard let text = await text(of: filePath), let workspaceId else {
            return nil
        }
        do {
            try await client.unsavedWrite(tabPath: newPath, workspaceId: workspaceId, text: text)
        } catch {
            warn(error)
            return nil
        }
        kept.insert(PathKey(newPath))
        discard([filePath])
        return newPath
    }

    // MARK: Writing

    /// A tab's text changed: it is written after a pause.
    func schedule(_ tabPath: String, _ text: @escaping @MainActor () -> String?) {
        guard isOn(), workspaceId != nil else {
            return
        }
        let key = PathKey(tabPath)
        waiting[key]?.timer.cancel()
        let timer = Task { [weak self, delay] in
            try? await Task.sleep(for: delay)
            if !Task.isCancelled {
                self?.writeNow(tabPath)
            }
        }
        waiting[key] = Waiting(timer: timer, text: text)
    }

    /// Writes a text that waits, as its editor goes away.
    func writeNow(_ tabPath: String) {
        let key = PathKey(tabPath)
        guard let one = waiting.removeValue(forKey: key) else {
            return
        }
        one.timer.cancel()
        guard let text = one.text(), let workspaceId else {
            return
        }
        kept.insert(key)
        enqueue(key) { [client] in
            try await client.unsavedWrite(tabPath: tabPath, workspaceId: workspaceId, text: text)
        }
    }

    /// The texts were saved, taken back or thrown away: nothing of them is kept.
    func discard(_ tabPaths: [String]) {
        for tabPath in tabPaths {
            let key = PathKey(tabPath)
            waiting.removeValue(forKey: key)?.timer.cancel()
            failed.remove(key)
            if kept.remove(key) != nil {
                enqueue(key) { [client] in
                    try await client.unsavedRemove(tabPaths: [tabPath])
                }
            }
        }
    }

    /// Writes everything that waits, and returns when nothing is on its way anymore.
    func flush() async {
        for key in Array(waiting.keys) {
            writeNow(key.path)
        }
        for chain in Array(chains.values) {
            await chain.task.value
        }
    }

    /// Whether the newest text of a tab is on disk.
    func isKept(_ tabPath: String) -> Bool {
        let key = PathKey(tabPath)
        return kept.contains(key) && !failed.contains(key) && waiting[key] == nil && chains[key] == nil
    }

    /// Something waits or is on its way.
    var isBusy: Bool { !waiting.isEmpty || !chains.isEmpty }

    private func enqueue(_ key: PathKey, _ work: @escaping @MainActor () async throws -> Void) {
        turns += 1
        let (turn, before) = (turns, chains[key]?.task)
        // It holds on to the store: a write goes to its end when the window is gone.
        let task = Task { [self] in
            await before?.value
            do {
                try await work()
                failed.remove(key)
            } catch {
                failed.insert(key)
                warn(error)
            }
            if chains[key]?.turn == turn {
                chains[key] = nil
            }
        }
        chains[key] = Chain(turn: turn, task: task)
    }

    /// Once for each window: a full disk would say it after every key.
    private func warn(_ error: any Error) {
        guard !hasWarned else {
            return
        }
        hasWarned = true
        tell(WorkspaceNote(.warning, "Could not keep unsaved changes", detail: WorkspaceStore.message(error)))
    }

    // MARK: Titles

    func setTitle(of tabPath: String, from text: String) {
        let title = UntitledTab.title(of: text)
        if titles[tabPath] != title {
            titles[tabPath] = title
        }
    }

    func forgetTitles(of tabPaths: [String]) {
        for tabPath in tabPaths where titles[tabPath] != nil {
            titles[tabPath] = nil
        }
    }
}
