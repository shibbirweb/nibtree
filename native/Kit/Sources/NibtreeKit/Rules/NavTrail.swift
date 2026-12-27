/// The crumbs of the Navigation Bar, and what their lists hold (`src/lib/navBar/navBarModel.ts`). Going through the
/// lists makes a trail of crumbs that may leave the path of the file.
extension [FileCrumb] {
    /// The crumb whose folder the list of a crumb shows: a file shows the one it is in.
    func listedIndex(of index: Int) -> Int {
        indices.contains(index) && self[index].kind == .file ? index - 1 : index
    }

    /// The entry that is selected when the list of a crumb opens: the next crumb, or the file itself.
    func selectedPath(at index: Int) -> String? {
        guard indices.contains(index) else {
            return nil
        }
        if self[index].kind == .file {
            return self[index].path
        }
        return index + 1 < count ? self[index + 1].path : nil
    }

    /// The crumb that Left goes to: the one before the folder that is listed, or `index` itself at the start.
    func previousIndex(of index: Int) -> Int {
        let previous = listedIndex(of: index) - 1
        return previous >= 0 ? previous : index
    }

    /// The crumb the bar opens on: the folder of the file, so its list has the file's neighbors.
    var openingIndex: Int { Swift.max(0, listedIndex(of: count - 1)) }

    /// The trail after an entry of the list of a crumb was gone into: it takes the place of what came after.
    func entering(_ item: NavItem, at index: Int) -> [FileCrumb] {
        let kind: FileCrumb.Kind =
            switch item.kind {
            case .workspaceFolder: .folder
            case .directory: .directory
            case .file: .file
            }
        let crumb = FileCrumb(name: item.name, path: item.path, kind: kind, isRepository: item.isRepository)
        return Array(prefix(listedIndex(of: index) + 1)) + [crumb]
    }
}

/// An entry of a list.
struct NavItem: Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case workspaceFolder, directory, file
    }

    let name: String
    /// Absolute.
    let path: String
    let kind: Kind
    var isRepository = false
    var isIgnored = false

    /// What a folder holds, in the core's order: folders first.
    static func all(in dirPath: String, _ entries: [DirEntry]) -> [NavItem] {
        entries.map { entry in
            NavItem(
                name: entry.name, path: WorkspacePaths.join(dirPath, entry.name),
                kind: entry.isDir ? .directory : .file, isRepository: entry.isRepo, isIgnored: entry.ignored)
        }
    }

    /// The list of the workspace: its folders.
    static func all(_ folders: [WorkspaceFolder], repoRoots: [String]) -> [NavItem] {
        let roots = Set(repoRoots.map { PathKey($0) })
        return folders.map { folder in
            NavItem(
                name: folder.name, path: folder.root, kind: .workspaceFolder,
                isRepository: roots.contains(PathKey(folder.root)))
        }
    }
}

/// A row of a list.
struct NavRow: Hashable, Sendable {
    let item: NavItem
    let name: MarkedText

    /// All entries without a query; else those whose names have its letters in their order, the best first.
    static func rows(_ items: [NavItem], query: String) -> [NavRow] {
        guard !SettingValues.trimmed(query).isEmpty else {
            return items.map { NavRow(item: $0, name: MarkedText($0.name)) }
        }
        let found = items.enumerated().compactMap { order, item in
            FuzzyMatch(query, in: item.name).map { match in
                (row: NavRow(item: item, name: MarkedText(item.name, match.indices)), score: match.score, order: order)
            }
        }
        return found.sorted { ($1.score, $0.order) < ($0.score, $1.order) }.map(\.row)
    }

    /// The row of a path, or the first.
    static func index(of path: String?, in rows: [NavRow]) -> Int {
        path.flatMap { path in rows.firstIndex { WorkspacePaths.isSame($0.item.path, path) } } ?? 0
    }
}
