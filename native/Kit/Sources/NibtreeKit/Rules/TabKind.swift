/// What a tab is, read from its path. A file's path is absolute; every other kind has a prefix that no absolute path
/// starts with (`src/lib/stores/pseudoTabs.ts` and the files it imports). What looks like a kind but does not read as
/// one is taken for a file, as in the current app.
public enum TabKind: Hashable, Sendable {
    case file
    case commit(repoRoot: String, commitId: String)
    case git(GitTab)
    case branch(BranchTab)
    /// A terminal in the editor area, by its number.
    case terminal(Int)
    case compare(CompareSide, CompareSide)
    /// Text that was never saved to a file.
    case untitled

    /// Views of the Git menu (`gitTabs.ts`).
    public enum GitTab: Hashable, Sendable {
        case fileHistory(repoRoot: String, filePath: String)
        /// Lines count from 1, and the last one is part of it.
        case lineHistory(repoRoot: String, filePath: String, lines: ClosedRange<Int>)
        case compare(repoRoot: String, filePath: String, revision: String)
        /// A file of a shelved change list.
        case shelf(repoRoot: String, filePath: String, shelfId: String)
        case reflog(repoRoot: String)
    }

    /// Views of the Branches popup, and the Changes tab (`branchTabs.ts`).
    public enum BranchTab: Hashable, Sendable {
        case compare(repoRoot: String, branchName: String, baseName: String)
        case worktree(repoRoot: String, revision: String)
        case changes(repoRoot: String)
    }

    /// A side of a comparison (`compareTabs.ts`): a file, or a text that was on the clipboard, by its number.
    public enum CompareSide: Hashable, Sendable {
        case file(String)
        case clipboard(Int)
    }

    public init(of tabPath: String) {
        self = Self.other(tabPath) ?? .file
    }

    public var isFile: Bool { self == .file }

    public var isCommit: Bool {
        if case .commit = self { true } else { false }
    }

    public static func isFile(_ tabPath: String) -> Bool {
        TabKind(of: tabPath).isFile
    }

    /// The repository of a commit, Git or branch tab.
    public var repoRoot: String? {
        switch self {
        case .file, .terminal, .compare, .untitled: return nil
        case .commit(let repoRoot, _): return repoRoot
        case .git(let tab):
            switch tab {
            case .fileHistory(let repoRoot, _), .lineHistory(let repoRoot, _, _), .compare(let repoRoot, _, _),
                .shelf(let repoRoot, _, _), .reflog(let repoRoot):
                return repoRoot
            }
        case .branch(let tab):
            switch tab {
            case .compare(let repoRoot, _, _), .worktree(let repoRoot, _), .changes(let repoRoot): return repoRoot
            }
        }
    }

    /// Whether a tab closes with a workspace folder: a file in it, and what belongs to a repository in it. Terminals
    /// stay, and so does a text without a file (`tabsInFolder`).
    static func closes(_ tabPath: String, with folderRoot: String) -> Bool {
        let kind = TabKind(of: tabPath)
        switch kind {
        case .file: return WorkspacePaths.isInside(folderRoot, tabPath)
        case .terminal, .untitled: return false
        case .compare(let left, let right):
            return [left, right].contains { side in
                if case .file(let path) = side {
                    return WorkspacePaths.isInside(folderRoot, path)
                }
                return false
            }
        case .commit, .git, .branch:
            return kind.repoRoot.map { WorkspacePaths.isInside(folderRoot, $0) } ?? false
        }
    }
}

// MARK: Reading a path

extension TabKind {
    private static func other(_ tabPath: String) -> TabKind? {
        // Most tabs are files, and `isFile` is asked often.
        guard tabPath.utf8.first != UInt8(ascii: "/") else {
            return nil
        }
        if let rest = tabPath.after("commit:") {
            return commit(rest)
        }
        if let rest = tabPath.after("git-") {
            return git(rest).map { .git($0) }
        }
        if let rest = tabPath.after("branches-") {
            return branch(rest).map { .branch($0) }
        }
        if let rest = tabPath.after("terminal:") {
            return terminal(rest)
        }
        if let rest = tabPath.after("compare-files:") {
            let sides = parts(rest).map { side($0) }
            guard sides.count == 2, let left = sides[0], let right = sides[1] else {
                return nil
            }
            return .compare(left, right)
        }
        if let id = tabPath.after("untitled:"), (1...32).contains(id.utf8.count), id.utf8.allSatisfy(\.isWord) {
            return .untitled
        }
        return nil
    }

    private static func commit(_ rest: String) -> TabKind? {
        guard let at = rest.utf8.firstIndex(of: UInt8(ascii: "@")) else {
            return nil
        }
        let commitId = String(rest[..<at])
        let repoRoot = String(rest[rest.utf8.index(after: at)...])
        guard (4...64).contains(commitId.utf8.count), commitId.utf8.allSatisfy(\.isHexDigit), !repoRoot.isEmpty
        else {
            return nil
        }
        return .commit(repoRoot: repoRoot, commitId: commitId)
    }

    private static func terminal(_ rest: String) -> TabKind? {
        guard (1...16).contains(rest.utf8.count), rest.utf8.allSatisfy(\.isDigit), rest.utf8.first != UInt8(ascii: "0"),
            let number = Int(rest), number <= 9_007_199_254_740_991
        else {
            return nil
        }
        return .terminal(number)
    }

    private static func git(_ rest: String) -> GitTab? {
        guard let (kind, values) = kindAndValues(rest), let repoRoot = values[0], !repoRoot.isEmpty else {
            return nil
        }
        if kind == "reflog" {
            return values.count == 1 ? .reflog(repoRoot: repoRoot) : nil
        }
        guard values.count > 1, let filePath = values[1], !filePath.isEmpty else {
            return nil
        }
        if kind == "fileHistory" {
            return values.count == 2 ? .fileHistory(repoRoot: repoRoot, filePath: filePath) : nil
        }
        guard values.count == 3, let extra = values[2], !extra.isEmpty else {
            return nil
        }
        switch kind {
        case "compare": return .compare(repoRoot: repoRoot, filePath: filePath, revision: extra)
        case "shelf": return .shelf(repoRoot: repoRoot, filePath: filePath, shelfId: extra)
        case "lineHistory":
            let ends = extra.split(separator: "-", omittingEmptySubsequences: false)
            guard ends.count == 2, ends.allSatisfy({ $0.utf8.allSatisfy(\.isDigit) }), let start = Int(ends[0]),
                let end = Int(ends[1]), start >= 1, end >= start
            else {
                return nil
            }
            return .lineHistory(repoRoot: repoRoot, filePath: filePath, lines: start...end)
        default: return nil
        }
    }

    private static func branch(_ rest: String) -> BranchTab? {
        guard let (kind, values) = kindAndValues(rest) else {
            return nil
        }
        let known = values.compactMap { $0 }.filter { !$0.isEmpty }
        guard known.count == values.count else {
            return nil
        }
        switch (kind, known.count) {
        case ("changes", 1): return .changes(repoRoot: known[0])
        case ("worktree", 2): return .worktree(repoRoot: known[0], revision: known[1])
        case ("compare", 3): return .compare(repoRoot: known[0], branchName: known[1], baseName: known[2])
        default: return nil
        }
    }

    private static func side(_ part: String) -> CompareSide? {
        if let number = part.after("c"), (1...9).contains(number.utf8.count), number.utf8.allSatisfy(\.isDigit) {
            return Int(number).map { .clipboard($0) }
        }
        guard let path = part.after("f").flatMap({ PercentCode.decoded($0) }), path.utf8.first == UInt8(ascii: "/")
        else {
            return nil
        }
        return .file(path)
    }

    /// "compare:%2Fw|main" as "compare" and its values; one that cannot be decoded is nil.
    private static func kindAndValues(_ rest: String) -> (kind: String, values: [String?])? {
        guard let colon = rest.utf8.firstIndex(of: UInt8(ascii: ":")) else {
            return nil
        }
        let values = parts(String(rest[rest.utf8.index(after: colon)...])).map { PercentCode.decoded($0) }
        return (String(rest[..<colon]), values)
    }

    /// At least one, which may be empty.
    private static func parts(_ text: String) -> [String] {
        text.utf8.split(separator: UInt8(ascii: "|"), omittingEmptySubsequences: false).map {
            String(decoding: $0, as: UTF8.self)
        }
    }
}

extension UInt8 {
    fileprivate var isDigit: Bool { (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(self) }
    fileprivate var isHexDigit: Bool {
        isDigit || (UInt8(ascii: "a")...UInt8(ascii: "f")).contains(self | 0x20)
    }
    fileprivate var isWord: Bool {
        isDigit || (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(self | 0x20)
    }
}

extension String {
    /// What follows a prefix, by its bytes; nil without it.
    fileprivate func after(_ prefix: String) -> String? {
        utf8.starts(with: prefix.utf8) ? String(decoding: utf8.dropFirst(prefix.utf8.count), as: UTF8.self) : nil
    }
}
