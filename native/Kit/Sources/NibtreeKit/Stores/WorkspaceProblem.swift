/// Something that went wrong and that the window shows, until the same thing works again or a person closes it.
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
    /// The one to show first.
    public var problem: WorkspaceProblem? {
        problems.min { $0.source.rank < $1.source.rank }
    }

    public func dismiss(_ problem: WorkspaceProblem) {
        problems.removeAll { $0.source == problem.source }
    }

    func report(_ source: WorkspaceProblem.Source, title: String, _ error: any Error) {
        // Nobody waits for the answer anymore: nothing went wrong.
        if error is CancellationError {
            return
        }
        report(WorkspaceProblem(source: source, title: title, detail: Self.message(error)))
    }

    func report(_ problem: WorkspaceProblem) {
        if problems.contains(problem) {
            return
        }
        dismiss(problem)
        problems.append(problem)
    }

    /// It works again.
    func resolve(_ source: WorkspaceProblem.Source) {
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
