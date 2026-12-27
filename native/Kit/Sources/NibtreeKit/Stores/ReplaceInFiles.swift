import Observation

/// Replace in Files (`src/lib/search/searchReplace.svelte.ts`). It counts first, asks with that count, and only then
/// writes the very same thing. Files with unsaved edits are never written. It lives as long as its window: a popup that
/// closes stops a count, but not a write, whose end is told anyway.
@MainActor
@Observable
public final class ReplaceInFiles {
    /// What is replaced. It is taken once, when the button is pressed: what is typed later changes nothing of it.
    struct Order: Hashable, Sendable {
        let query: String
        let options: TextSearchOptions
        let replacement: String
        let target: ReplaceTarget
    }

    /// What the popup does once it is over.
    enum End: Sendable {
        /// The files are others now.
        case written
        /// Nothing was written, and the person goes on typing.
        case left
    }

    private(set) var phase: ReplacePhase?

    /// The files with unsaved edits in every window of the app.
    @ObservationIgnored public var unsavedPaths: () -> [String]

    private let texts: FilesInEditor
    private var workspace: WorkspaceStore { texts.workspace }
    /// The number of the last call. A count that was stopped, or whose popup closed, has an older one.
    @ObservationIgnored private var replaceId = 0
    @ObservationIgnored private var onEnd: (End) -> Void = { _ in }

    init(texts: FilesInEditor) {
        self.texts = texts
        unsavedPaths = { [weak texts] in texts?.unsavedPaths ?? [] }
    }

    /// The button: it replaces, and stops while something runs.
    func press(_ order: Order) {
        guard phase == nil else {
            stop()
            return
        }
        let countId = SearchNumbers.next()
        replaceId = countId
        phase = .counting
        Task {
            await run(order, countId, workspace.folders.map(\.root))
        }
    }

    /// Ends a count at once. A write ends after the file it is on, and then says how far it came.
    func stop() {
        guard let phase else {
            return
        }
        let stopId = SearchNumbers.next()
        if phase == .counting {
            replaceId = stopId
            self.phase = nil
        }
        Task { [client = workspace.client, window = workspace.windowLabel] in
            try? await client.replaceInFilesCancel(replaceId: stopId, window: window)
        }
    }

    /// A popup opened. A write that the one before began ends in it.
    func join(onEnd: @escaping (End) -> Void) {
        self.onEnd = onEnd
    }

    /// The popup closed.
    func leave() {
        onEnd = { _ in }
        if phase == .counting {
            stop()
        } else if phase == nil {
            // A question that is still open leads nowhere now.
            replaceId = SearchNumbers.next()
        }
    }

    private func run(_ order: Order, _ countId: Int, _ roots: [String]) async {
        let counted = await call(order, countId, roots, isCount: true)
        guard countId == replaceId else {
            return
        }
        phase = nil
        let count: ReplaceOutcome
        switch counted {
        case .success(let outcome): count = outcome
        case .failure(let error):
            tellFailure(error)
            return
        }
        guard !count.cancelled else {
            return
        }
        guard let question = ReplaceWords.question(count, replacement: order.replacement) else {
            let why = ReplaceWords.nothing(count)
            workspace.tell(WorkspaceNote(.info, "Nothing to replace", detail: why.isEmpty ? nil : why))
            return
        }
        let isConfirmed = await texts.host.dialogs.confirm(question)
        guard countId == replaceId, phase == nil else {
            return
        }
        guard isConfirmed, workspace.folders.map(\.root) == roots else {
            onEnd(.left)
            return
        }
        await write(order, roots)
    }

    private func write(_ order: Order, _ roots: [String]) async {
        let writeId = SearchNumbers.next()
        replaceId = writeId
        phase = .writing
        // Asked for again: a file may have been edited while the question was open.
        let written = await call(order, writeId, roots, isCount: false)
        phase = nil
        switch written {
        case .success(let outcome):
            workspace.tell(ReplaceWords.summary(outcome))
            if !outcome.files.isEmpty {
                workspace.filesWritten(outcome.files.map(\.path))
            }
        case .failure(let error): tellFailure(error)
        }
        // Also after a failure: nobody knows how far it came.
        onEnd(.written)
    }

    private func call(
        _ order: Order, _ replaceId: Int, _ roots: [String], isCount: Bool
    ) async -> Result<ReplaceOutcome, any Error> {
        let request = ReplaceRequest(
            query: order.query, options: order.options, replacement: order.replacement, target: order.target,
            skipPaths: unsavedPaths(), preview: isCount)
        do {
            return .success(
                try await workspace.client.replaceInFiles(
                    workspaceRoots: roots, replaceId: replaceId, request: request, window: workspace.windowLabel))
        } catch {
            return .failure(error)
        }
    }

    private func tellFailure(_ error: any Error) {
        workspace.tell(WorkspaceNote(.error, "Replace failed", detail: WorkspaceStore.message(error)))
    }
}
