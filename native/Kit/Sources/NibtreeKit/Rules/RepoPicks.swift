/// A line of a filterable list; the library's `NPickItem` for the kit, which cannot see it.
public struct PickChoice: Hashable, Sendable {
    /// What the pick answers; no two lines of a list have the same.
    public let value: String
    public let label: String
    /// Dimmed after the label.
    public let description: String?
    /// Lines of one group are listed under its name.
    public let group: String?
    /// Always listed, whatever the filter.
    public let isPinned: Bool

    public init(
        value: String, label: String, description: String? = nil, group: String? = nil, isPinned: Bool = false
    ) {
        self.value = value
        self.label = label
        self.description = description
        self.group = group
        self.isPinned = isPinned
    }
}

/// What the editors show, as far as it says which repository a person looks at.
public enum ScreenContent: Hashable, Sendable {
    /// The Log or an empty editor.
    case nothing
    /// The diff of a change selected in this repository.
    case change(repoRoot: String?)
    case file(path: String)
    /// A tab of a repository: a commit, a history or a branch.
    case tab(repoRoot: String)
    /// A terminal tab, with the folder it runs in when that is known.
    case terminal(folder: String?)
}

/// The repository tied to what is on the screen.
public enum ScreenRepository: Hashable, Sendable {
    case repository(root: String)
    /// A file outside every repository.
    case outside
    /// Nothing in particular: the active repository stands.
    case active
}

/// The status bar's repository picker with its Auto line (`src/lib/views/repoSelection.ts`).
public enum RepoPicks {
    /// The value of the Auto line; every other value is a repository's root.
    public static let auto = "auto"

    /// Auto first, then every repository with its branch and folder. The current choice says "selected". The current app
    /// puts two spaces between the parts, which its page shows as one.
    public static func items(
        _ repositories: [RepoInfo], statuses: [String: RepoStatus], isAuto: Bool, activeRoot: String?
    ) -> [PickChoice] {
        let first = PickChoice(
            value: auto, label: "Auto", description: (isAuto ? "selected " : "") + "follows the open tab")
        return [first] + repositories.map { repo in
            let isSelected = !isAuto && repo.root == activeRoot
            let folder = repo.relativePath.isEmpty || repo.relativePath == repo.name ? nil : repo.relativePath
            let parts = [
                isSelected ? "selected" : nil, ChangeWords.statusBranch(statuses[repo.root]?.head), folder,
            ].compactMap { $0 }
            return PickChoice(
                value: repo.root, label: repo.name,
                description: parts.isEmpty ? nil : parts.joined(separator: " "), group: "Repositories")
        }
    }

    public static func screenRepository(
        of content: ScreenContent, in repositories: [RepoInfo]
    ) -> ScreenRepository {
        switch content {
        case .nothing:
            return .active
        case .change(let repoRoot):
            return known(repoRoot, in: repositories)
        case .tab(let repoRoot):
            return known(repoRoot, in: repositories)
        case .terminal(let folder):
            return known(
                folder.flatMap { WorkspacePaths.repository(for: $0, in: repositories)?.root }, in: repositories)
        case .file(let path):
            return WorkspacePaths.repository(for: path, in: repositories).map { .repository(root: $0.root) }
                ?? .outside
        }
    }

    private static func known(_ repoRoot: String?, in repositories: [RepoInfo]) -> ScreenRepository {
        guard let repoRoot, repositories.contains(where: { $0.root == repoRoot }) else {
            return .active
        }
        return .repository(root: repoRoot)
    }
}
