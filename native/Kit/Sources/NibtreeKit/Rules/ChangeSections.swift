/// Which side of the index a change is on (`DiffArea`).
public enum ChangeArea: String, Codable, CaseIterable, Sendable {
    case staged
    case unstaged

    public var other: ChangeArea { self == .staged ? .unstaged : .staged }
}

/// A group of files under a repository, in the order they are shown.
public enum ChangeGroup: String, CaseIterable, Sendable {
    case conflicts
    case staged
    case unstaged

    public var title: String {
        switch self {
        case .conflicts: "Conflicts"
        case .staged: "Staged"
        case .unstaged: "Changes"
        }
    }

    /// A conflict has no side.
    public var area: ChangeArea? {
        switch self {
        case .conflicts: nil
        case .staged: .staged
        case .unstaged: .unstaged
        }
    }
}

/// A repository with its changed files by group (`src/lib/views/changes/sections.ts`).
public struct RepoSection: Identifiable, Equatable, Sendable {
    public let repo: RepoInfo
    /// Nil while the first status of this repository is loading.
    public let status: RepoStatus?
    public let conflicts: [FileStatus]
    /// A partly staged file is in both groups.
    public let staged: [FileStatus]
    public let unstaged: [FileStatus]

    public var id: String { repo.root }
    /// Files, so a partly staged one counts once.
    public var changeCount: Int { status?.files.count ?? 0 }

    public init(repo: RepoInfo, status: RepoStatus?) {
        self.repo = repo
        self.status = status
        let files = status?.files ?? []
        conflicts = files.filter(\.conflicted)
        staged = files.filter { !$0.conflicted && $0.staged != nil }
        unstaged = files.filter { !$0.conflicted && $0.unstaged != nil }
    }

    public func files(in group: ChangeGroup) -> [FileStatus] {
        switch group {
        case .conflicts: conflicts
        case .staged: staged
        case .unstaged: unstaged
        }
    }

    public func files(in area: ChangeArea) -> [FileStatus] {
        area == .staged ? staged : unstaged
    }
}

public enum ChangeSections {
    /// One section per repository, in repository order.
    public static func sections(_ repos: [RepoInfo], statuses: [String: RepoStatus]) -> [RepoSection] {
        repos.map { RepoSection(repo: $0, status: statuses[$0.root]) }
    }

    /// Sections with changes, and the rest (clean or still loading).
    public static func split(_ sections: [RepoSection]) -> (changed: [RepoSection], clean: [RepoSection]) {
        (sections.filter { $0.changeCount > 0 }, sections.filter { $0.changeCount == 0 })
    }

    /// The path inside its folder is worth showing next to the name.
    public static func showsRelativePath(_ repo: RepoInfo) -> Bool {
        !repo.relativePath.isEmpty && repo.relativePath != repo.name
    }

    /// A file's path with its repository in front when there are several.
    public static func displayPath(_ filePath: String, in repo: RepoInfo?, multiRepo: Bool) -> String {
        guard multiRepo, let repo else {
            return filePath
        }
        let prefix = repo.relativePath.isEmpty ? repo.name : repo.relativePath
        return prefix.isEmpty ? filePath : "\(prefix)/\(filePath)"
    }
}
