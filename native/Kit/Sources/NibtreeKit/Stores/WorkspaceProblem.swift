/// Something that went wrong, kept until the same thing works again. It is told when it happens, as a toast and in the
/// Notifications panel; only one that the current app has no toast for stands in a banner (`banner`).
public struct WorkspaceProblem: Identifiable, Hashable, Sendable {
    /// What failed. There is one problem for each.
    public enum Source: Hashable, Sendable {
        case opening(path: String)
        /// Folders of a workspace file that are gone; the others opened.
        case missingFolders
        case newWindow
        case adding
        case workspaceFile
        /// Work on a repository, by its label.
        case action(String)
        case scanning
        case watching
        case events
        case branches
        case status(repoRoot: String)

        /// A folder that is gone also makes every status fail: the cause is shown before what follows from it.
        var rank: Int {
            switch self {
            case .opening: 0
            case .missingFolders: 1
            case .newWindow: 2
            case .adding: 3
            case .workspaceFile: 4
            case .action: 5
            case .scanning: 6
            case .watching: 7
            case .events: 8
            case .branches: 9
            case .status: 10
            }
        }

        /// The app tries it by itself, again and again: it is told once, until it works again. What a person asked for
        /// is told each time.
        var isBackground: Bool {
            switch self {
            case .scanning, .watching, .events, .branches, .status: true
            case .opening, .missingFolders, .newWindow, .adding, .workspaceFile, .action: false
            }
        }

        /// The current app says nothing about it, so no toast either: it stands in the window until it works again.
        var isStanding: Bool { self == .events }
    }

    public let source: Source
    public let title: String
    public let detail: String

    public var id: Source { source }

    /// About folders that were to open.
    var isOfOpening: Bool {
        switch source {
        case .opening, .missingFolders: true
        default: false
        }
    }
}

extension WorkspaceStore {
    /// The one that explains the others.
    public var problem: WorkspaceProblem? {
        problems.min { $0.source.rank < $1.source.rank }
    }

    /// The one that stands in the window.
    public var banner: WorkspaceProblem? {
        problems.first(where: \.source.isStanding)
    }

    public func dismiss(_ problem: WorkspaceProblem) {
        problems.removeAll { $0.source == problem.source }
    }

    /// `place` is the repository's name for work on one.
    func report(_ source: WorkspaceProblem.Source, title: String, _ error: any Error, in place: String? = nil) {
        // Nobody waits for the answer anymore: nothing went wrong.
        if error is CancellationError {
            return
        }
        report(WorkspaceProblem(source: source, title: title, detail: Self.message(error)), in: place)
    }

    func report(_ problem: WorkspaceProblem, in place: String? = nil) {
        // A repeated one must not write when nothing is new.
        if !problems.contains(problem) {
            dismiss(problem)
            problems.append(problem)
        }
        guard !problem.source.isStanding, isWorthTelling(problem.source) else {
            return
        }
        told.insert(problem.source)
        tell(
            WorkspaceNote(
                problem.source == .missingFolders ? .info : .error, problem.title,
                detail: problem.detail.isEmpty ? nil : problem.detail, source: place))
    }

    private func isWorthTelling(_ source: WorkspaceProblem.Source) -> Bool {
        // Only the active repository's status, as in the current app: the others are read along with it.
        if case .status(let repoRoot) = source, repoRoot != activeRepository?.root {
            return false
        }
        return !source.isBackground || !told.contains(source)
    }

    /// It works again.
    func resolve(_ source: WorkspaceProblem.Source) {
        told.remove(source)
        // Asked after every read, so it must not write when there is nothing to take away.
        if problems.contains(where: { $0.source == source }) {
            problems.removeAll { $0.source == source }
        }
    }

    /// Another folder is asked for: what went wrong with the one before says nothing anymore.
    func forgetOpenings() {
        if problems.contains(where: \.isOfOpening) {
            problems.removeAll(where: \.isOfOpening)
        }
    }

    static func message(_ error: any Error) -> String {
        (error as? CoreError)?.message ?? "\(error)"
    }
}
