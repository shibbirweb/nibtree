/// A tab's name in the strip and its tooltip, for each kind of tab (`gitTabTitle`, `branchTabTitle` and
/// `compareTabTitle` in `src/lib`). What only a store knows, such as a terminal's own name, comes with its part.
public struct TabTitle: Hashable, Sendable {
    public let name: String
    public let tooltip: String

    init(_ name: String, _ tooltip: String) {
        self.name = name
        self.tooltip = tooltip
    }

    init(of tabPath: String) {
        let kind = TabKind(of: tabPath)
        let repoName = kind.repoRoot.map { Self.last($0) } ?? ""
        switch kind {
        case .file:
            self.init(Self.last(tabPath), tabPath)
        case .commit(_, let commitId):
            let shortId = String(commitId.prefix(8))
            self.init(shortId, "Commit \(shortId) (\(repoName))")
        case .terminal:
            self.init("Terminal", "Terminal")
        case .untitled:
            self.init("Untitled", "Untitled (not saved to a file yet)")
        case .git(let tab):
            self = Self.git(tab, repoName)
        case .branch(let tab):
            self = Self.branch(tab, repoName)
        case .compare(let left, let right):
            self = Self.compare(left, right)
        }
    }

    private static func last(_ path: String) -> String { FilePath.split(path).name }

    private static func git(_ tab: TabKind.GitTab, _ repoName: String) -> TabTitle {
        switch tab {
        case .fileHistory(_, let filePath):
            return TabTitle("History: \(last(filePath))", "History of \(filePath) (\(repoName))")
        case .lineHistory(_, let filePath, let range):
            let lines = range.count == 1 ? "\(range.lowerBound)" : "\(range.lowerBound)-\(range.upperBound)"
            return TabTitle(
                "History: \(last(filePath)):\(lines)", "History of lines \(lines) of \(filePath) (\(repoName))")
        case .compare(_, let filePath, let revision):
            let label = revisionLabel(revision)
            return TabTitle(
                "\(last(filePath)) vs \(label)",
                "\(filePath) at \(label) compared with the working copy (\(repoName))")
        case .shelf(_, let filePath, _):
            return TabTitle("Shelved: \(last(filePath))", "\(filePath) in shelved changes (\(repoName))")
        case .reflog:
            return TabTitle("Reflog: \(repoName)", "Reflog of \(repoName)")
        }
    }

    /// A full hash cut to 8 characters; a branch stays.
    static func revisionLabel(_ revision: String) -> String {
        let isHash = (40...64).contains(revision.utf8.count)
            && revision.unicodeScalars.allSatisfy { $0.isASCII && $0.properties.isASCIIHexDigit }
        return isHash ? String(revision.prefix(8)) : revision
    }

    private static func branch(_ tab: TabKind.BranchTab, _ repoName: String) -> TabTitle {
        switch tab {
        case .compare(_, let branchName, let baseName):
            return TabTitle(
                "\(branchName) vs \(baseName)", "\(branchName) compared with \(baseName) (\(repoName))")
        case .worktree(_, let revision):
            return TabTitle(
                "\(revision) vs Working Tree", "\(revision) compared with the working tree (\(repoName))")
        case .changes:
            return TabTitle("Changes: \(repoName)", "Uncommitted changes in \(repoName)")
        }
    }

    private static func compare(_ left: TabKind.CompareSide, _ right: TabKind.CompareSide) -> TabTitle {
        var names = [left, right].map { side -> String in
            if case .file(let path) = side { last(path) } else { "Clipboard" }
        }
        if case .file(let first) = left, case .file(let second) = right, names[0] == names[1] {
            names = [first, second].map { "\(last($0)) (\(folderName($0)))" }
        }
        let paths = [left, right].map { side -> String in
            if case .file(let path) = side { path } else { "the clipboard" }
        }
        return TabTitle("\(names[0]) vs \(names[1])", "\(paths[0]) compared with \(paths[1])")
    }

    private static func folderName(_ path: String) -> String {
        let folder = FilePath.parent(of: path)
        let name = last(folder)
        return name.isEmpty ? folder : name
    }
}

extension EditorTab {
    /// What the pointer over the tab says.
    public var tooltip: String {
        let isPassing = isPreview && TabKind.isFile(path)
        return TabTitle(of: path).tooltip + (isPassing ? " (preview: double-click to keep open)" : "")
    }
}

extension EditorGroup {
    /// The names of its tabs, in their order.
    public var labels: [TabLabel] { TabLabel.labels(of: tabs.map(\.path)) }
}

/// How a tab is named in its strip.
public struct TabLabel: Hashable, Sendable {
    public let name: String
    /// As much of its folder as tells it from another tab with the same name.
    public let hint: String?

    public init(name: String, hint: String?) {
        self.name = name
        self.hint = hint
    }

    /// The labels of a strip's tabs, in their order (`tabLabels` in `src/lib/stores/tabs.ts`).
    static func labels(of tabPaths: [String]) -> [TabLabel] {
        let names = tabPaths.map { TabTitle(of: $0).name }
        var places: [PathKey: [Int]] = [:]
        for (index, tabPath) in tabPaths.enumerated() where TabKind.isFile(tabPath) {
            places[PathKey(names[index]), default: []].append(index)
        }
        var hints: [Int: String] = [:]
        for same in places.values where same.count > 1 {
            for (index, hint) in zip(same, TabHints.folders(of: same.map { tabPaths[$0] })) {
                hints[index] = hint
            }
        }
        return names.enumerated().map { TabLabel(name: $1, hint: hints[$0]) }
    }
}

/// The shortest end of each folder that tells files with one name apart (`tabHints.ts`): two worktrees' src/prices.ts
/// read "shop/src" and "shop-fix-tax/src".
enum TabHints {
    /// Nil for a path without a folder.
    static func folders(of paths: [String]) -> [String?] {
        let folders = paths.map { path in
            FilePath.split(path).directory.utf8.split(separator: UInt8(ascii: "/")).map {
                PathKey(String(decoding: $0, as: UTF8.self))
            }
        }
        return folders.enumerated().map { index, parts -> String? in
            guard !parts.isEmpty else {
                return nil
            }
            let depth = (1...parts.count).first { depth in
                let end = parts.suffix(depth)
                return !folders.enumerated().contains { other, theirs in
                    other != index && theirs.suffix(depth).elementsEqual(end)
                }
            }
            return parts.suffix(depth ?? parts.count).map(\.path).joined(separator: "/")
        }
    }
}
