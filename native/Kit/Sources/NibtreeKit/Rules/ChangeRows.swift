/// Which parts of the Changes list are folded (`src/lib/views/changes/layout.svelte.ts`).
public struct ChangesLayout: Equatable, Sendable {
    /// With more clean repositories than this, their list starts folded.
    static let mostCleanShown = 3

    private struct Key: Hashable, Sendable {
        let repoRoot: String
        let group: ChangeGroup
    }

    private var foldedRepositories: Set<String> = []
    private var foldedGroups: Set<Key> = []
    /// Nil until someone folds or opens it.
    private var cleanIsOpen: Bool?

    public init() {}

    public func isRepositoryOpen(_ repoRoot: String) -> Bool {
        !foldedRepositories.contains(repoRoot)
    }

    public mutating func toggleRepository(_ repoRoot: String) {
        foldedRepositories.formSymmetricDifference([repoRoot])
    }

    public func isOpen(_ group: ChangeGroup, in repoRoot: String) -> Bool {
        !foldedGroups.contains(Key(repoRoot: repoRoot, group: group))
    }

    public mutating func toggle(_ group: ChangeGroup, in repoRoot: String) {
        foldedGroups.formSymmetricDifference([Key(repoRoot: repoRoot, group: group)])
    }

    public func isCleanOpen(count: Int) -> Bool {
        cleanIsOpen ?? (count <= Self.mostCleanShown)
    }

    public mutating func toggleClean(count: Int) {
        cleanIsOpen = !isCleanOpen(count: count)
    }
}

/// One row of the Changes list. The list is flat, so that only the rows in view are made.
public enum ChangeRow: Identifiable, Equatable, Sendable {
    /// A repository over its groups, when there are several.
    case repository(RepoInfo, changeCount: Int, operation: OpState?, isOpen: Bool)
    case group(ChangeGroup, repoRoot: String, count: Int, isOpen: Bool)
    case file(FileStatus, group: ChangeGroup, repoRoot: String)
    /// There is nothing to show, and why.
    case nothing(title: String)
    case cleanRepositories(count: Int, isOpen: Bool)
    /// A repository without changes, or one whose status is still read.
    case cleanRepository(RepoInfo, isLoading: Bool, operation: OpState?)

    public var id: String {
        switch self {
        case .repository(let repo, _, _, _): "repository\n\(repo.root)"
        case .group(let group, let repoRoot, _, _): "\(group.rawValue)\n\(repoRoot)"
        case .file(let file, let group, let repoRoot): Self.fileId(file.path, group: group, repoRoot: repoRoot)
        case .nothing: "nothing"
        case .cleanRepositories: "clean"
        case .cleanRepository(let repo, _, _): "clean\n\(repo.root)"
        }
    }

    /// The id of the row a selection is on.
    public static func id(of selection: FileSelection) -> String {
        fileId(
            selection.path, group: selection.area == .staged ? .staged : .unstaged, repoRoot: selection.repoRoot)
    }

    private static func fileId(_ filePath: String, group: ChangeGroup, repoRoot: String) -> String {
        // The length tells two spellings of an accent apart, which are the same `String`.
        "\(group.rawValue)\n\(repoRoot)\n\(filePath.utf8.count) \(filePath)"
    }

    /// The whole list: each changed repository with its groups, then the clean ones. One repository alone has no
    /// heading.
    /// `groups` gives those of a repository that is open; the store's remembers them.
    static func rows(
        _ sections: [RepoSection], layout: ChangesLayout,
        groups: (RepoSection, ChangesLayout) -> [ChangeRow] = ChangeRow.groups
    ) -> [ChangeRow] {
        guard sections.count > 1 else {
            return sections.first.map { section in
                section.status != nil && section.changeCount == 0
                    ? [.nothing(title: "Working tree clean")] : groups(section, layout)
            } ?? []
        }
        let (changed, clean) = ChangeSections.split(sections)
        var rows: [ChangeRow] = []
        if changed.isEmpty, sections.allSatisfy({ $0.status != nil }) {
            rows.append(.nothing(title: "No changes in \(sections.count) repositories"))
        }
        for section in changed {
            let isOpen = layout.isRepositoryOpen(section.repo.root)
            rows.append(
                .repository(
                    section.repo, changeCount: section.changeCount, operation: operation(section), isOpen: isOpen))
            if isOpen {
                rows += groups(section, layout)
            }
        }
        guard !clean.isEmpty else {
            return rows
        }
        let isOpen = layout.isCleanOpen(count: clean.count)
        rows.append(.cleanRepositories(count: clean.count, isOpen: isOpen))
        if isOpen {
            rows += clean.map {
                .cleanRepository($0.repo, isLoading: $0.status == nil, operation: operation($0))
            }
        }
        return rows
    }

    static func groups(_ section: RepoSection, _ layout: ChangesLayout) -> [ChangeRow] {
        let repoRoot = section.repo.root
        return ChangeGroup.allCases.flatMap { group -> [ChangeRow] in
            let files = section.files(in: group)
            guard !files.isEmpty else {
                return []
            }
            let isOpen = layout.isOpen(group, in: repoRoot)
            let heading = ChangeRow.group(group, repoRoot: repoRoot, count: files.count, isOpen: isOpen)
            return [heading] + (isOpen ? files.map { .file($0, group: group, repoRoot: repoRoot) } : [])
        }
    }

    /// The operation a repository is in the middle of, if this app has a word for it.
    private static func operation(_ section: RepoSection) -> OpState? {
        section.status.flatMap { ChangeWords.operation($0.op.kind) == nil ? nil : $0.op }
    }
}

/// The room above a row, between the parts of the list.
public enum ChangeRoom: Hashable, Sendable {
    /// Above a repository's second and third group.
    case group
    case repository
    case cleanRepositories

    /// By the ids of the rows; the others have none.
    static func rooms(_ rows: [ChangeRow]) -> [String: ChangeRoom] {
        var rooms: [String: ChangeRoom] = [:]
        var (hasGroup, hasRepository) = (false, false)
        for (index, row) in rows.enumerated() {
            switch row {
            case .repository:
                if hasRepository {
                    rooms[row.id] = .repository
                }
                (hasGroup, hasRepository) = (false, true)
            case .group:
                if hasGroup {
                    rooms[row.id] = .group
                }
                hasGroup = true
            case .cleanRepositories where index > 0:
                rooms[row.id] = .cleanRepositories
            case .file, .nothing, .cleanRepositories, .cleanRepository:
                break
            }
        }
        return rooms
    }
}
