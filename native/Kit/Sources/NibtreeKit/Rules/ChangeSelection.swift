/// The selected row of the Changes list: a file in one repository, on one side of the index.
public struct FileSelection: Hashable, Sendable {
    public let repoRoot: String
    public let path: String
    public let area: ChangeArea

    public init(repoRoot: String, path: String, area: ChangeArea) {
        self.repoRoot = repoRoot
        self.path = path
        self.area = area
    }

    /// By bytes: a repository may hold a file of each spelling of an accent.
    public static func == (first: FileSelection, second: FileSelection) -> Bool {
        first.area == second.area && WorkspacePaths.isSame(first.path, second.path)
            && WorkspacePaths.isSame(first.repoRoot, second.repoRoot)
    }
}

public enum ChangeSelection {
    /// The rows that can be selected (staged, then unstaged) in the order shown, without the hidden groups.
    public static func rows(
        _ sections: [RepoSection], isHidden: (_ repoRoot: String, _ group: ChangeGroup) -> Bool = { _, _ in false }
    ) -> [FileSelection] {
        sections.flatMap { section in
            ChangeGroup.allCases.flatMap { group -> [FileSelection] in
                guard let area = group.area, !isHidden(section.repo.root, group) else {
                    return []
                }
                return section.files(in: group).map {
                    FileSelection(repoRoot: section.repo.root, path: $0.path, area: area)
                }
            }
        }
    }

    public static func file(_ selection: FileSelection, in sections: [RepoSection]) -> FileStatus? {
        sections.first { $0.repo.root == selection.repoRoot }?
            .files(in: selection.area).first { WorkspacePaths.isSame($0.path, selection.path) }
    }

    /// Keeps a selection valid after a status change: the same row, else the same file on the other side (it was
    /// staged or unstaged), else the row nearest to `lastIndex`, rather one of the same repository.
    public static func resolve(
        _ current: FileSelection?, sections: [RepoSection], rows: [FileSelection], lastIndex: Int
    ) -> FileSelection? {
        if let current {
            if file(current, in: sections) != nil {
                return current
            }
            let moved = FileSelection(repoRoot: current.repoRoot, path: current.path, area: current.area.other)
            if file(moved, in: sections) != nil {
                return moved
            }
        }
        guard !rows.isEmpty else {
            return nil
        }
        let target = max(0, min(lastIndex, rows.count - 1))
        let own = rows.indices.filter { rows[$0].repoRoot == current?.repoRoot }
        // The first of two rows equally near.
        let nearest = own.min { abs($0 - target) < abs($1 - target) }
        return rows[nearest ?? target]
    }

    /// The row the arrow keys go to: `offset` rows on, stopping at both ends. Without a row in view it starts at the
    /// first one, or going up at the last one.
    public static func moved(_ current: FileSelection?, by offset: Int, in rows: [FileSelection]) -> FileSelection? {
        guard !rows.isEmpty else {
            return nil
        }
        guard let current, let index = rows.firstIndex(of: current) else {
            return offset > 0 ? rows.first : rows.last
        }
        return rows[max(0, min(rows.count - 1, index + offset))]
    }
}
