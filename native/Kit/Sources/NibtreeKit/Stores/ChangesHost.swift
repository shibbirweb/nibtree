/// What the Changes list needs of its window.
@MainActor
public struct ChangesHost {
    public var dialogs = WindowDialogs()
    /// Puts a text on the clipboard of macOS; false when it did not take it.
    public var copyText: (String) -> Bool = { _ in false }
    /// Opens a file in a tab that stays.
    public var openFile: (_ filePath: String) -> Void = { _ in }
    public var showPanel: () -> Void = {}
    /// Someone went to a change, which Back comes back to.
    public var record: (NavPlace) -> Void = { _ in }

    public init() {}
}

/// Keeps what was worked out of a status for as long as the status is the same, so that a change in one repository of
/// many does not build the rows of the others again.
@MainActor
final class ChangeRowsMemory {
    private struct Rows {
        let section: RepoSection
        let isOpen: [Bool]
        let rows: [ChangeRow]
    }

    private var sections: [String: RepoSection] = [:]
    private var rows: [String: Rows] = [:]
    /// How often the rows of a repository were built, for a test.
    private(set) var builds = 0

    func sections(of repositories: [RepoInfo], statuses: [String: RepoStatus]) -> [RepoSection] {
        let found = repositories.map { repo in
            // The files of two equal statuses are the same array, which takes no time to compare.
            if let known = sections[repo.root], known.repo == repo, known.status == statuses[repo.root] {
                return known
            }
            return RepoSection(repo: repo, status: statuses[repo.root])
        }
        sections = Dictionary(found.map { ($0.repo.root, $0) }) { first, _ in first }
        rows = rows.filter { sections[$0.key] != nil }
        return found
    }

    func groups(_ section: RepoSection, _ layout: ChangesLayout) -> [ChangeRow] {
        let repoRoot = section.repo.root
        let isOpen = ChangeGroup.allCases.map { layout.isOpen($0, in: repoRoot) }
        if let known = rows[repoRoot], known.isOpen == isOpen, known.section == section {
            return known.rows
        }
        builds += 1
        let built = ChangeRow.groups(section, layout)
        rows[repoRoot] = Rows(section: section, isOpen: isOpen, rows: built)
        return built
    }
}
