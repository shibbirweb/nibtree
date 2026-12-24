// The status of a repository (src-tauri/src/git/status.rs, opstate.rs and submodule.rs).

public enum ChangeKind: CoreWord {
    case added
    case modified
    case deleted
    case renamed
    case typechange
    case untracked
    case unknown(String)

    public static let known: [ChangeKind] = [.added, .modified, .deleted, .renamed, .typechange, .untracked]

    public var word: String {
        switch self {
        case .added: "added"
        case .modified: "modified"
        case .deleted: "deleted"
        case .renamed: "renamed"
        case .typechange: "typechange"
        case .untracked: "untracked"
        case .unknown(let word): word
        }
    }
}

/// What changed in a submodule, as `git status` says it.
public struct SubmoduleChange: Codable, Hashable, Sendable {
    public let newCommits: Bool
    public let modifiedContent: Bool
    public let untrackedContent: Bool
}

public struct FileStatus: Codable, Hashable, Sendable {
    /// Inside the repository.
    public let path: String
    /// The path before a staged rename.
    public let origPath: String?
    public let staged: ChangeKind?
    public let unstaged: ChangeKind?
    public let conflicted: Bool
    public let submodule: SubmoduleChange?
}

public struct HeadInfo: Codable, Hashable, Sendable {
    /// Nil when HEAD is detached.
    public let branch: String?
    public let shortId: String?
    /// A new repository without a commit.
    public let unborn: Bool
    public let upstream: String?
    public let ahead: Int
    public let behind: Int
}

/// The operation a repository is in the middle of.
public enum OpKind: CoreWord {
    case none
    case merge
    case rebase
    case cherryPick
    case revert
    case other
    case unknown(String)

    public static let known: [OpKind] = [.none, .merge, .rebase, .cherryPick, .revert, .other]

    public var word: String {
        switch self {
        case .none: "none"
        case .merge: "merge"
        case .rebase: "rebase"
        case .cherryPick: "cherryPick"
        case .revert: "revert"
        case .other: "other"
        case .unknown(let word): word
        }
    }
}

public struct OpState: Codable, Hashable, Sendable {
    public let kind: OpKind
    /// For the banner, "Merging feature/login into main" for example.
    public let description: String
    public let oursLabel: String
    public let theirsLabel: String
}

public struct RepoStatus: Codable, Hashable, Sendable {
    public let head: HeadInfo
    public let op: OpState
    /// While a `git bisect` runs: a fingerprint of its log, so every mark changes the status.
    public let bisect: String?
    public let files: [FileStatus]
}

public struct StatusSnapshot: Codable, Hashable, Sendable {
    public let hash: String
    /// Nil when the hash the caller sent still matched.
    public let status: RepoStatus?
}
