/// What Add to .gitignore offers for a file or folder (`src/lib/ignore/gitignore.ts`): patterns that git reads as the
/// literal path. They are worked out on characters of Unicode, as an accent after a "*" does not hide it from git.
public struct IgnoreChoice: Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        case file, folder
        case fileExtension

        public var hint: String {
            switch self {
            case .file: "this file"
            case .folder: "this folder"
            case .fileExtension: "this extension"
            }
        }
    }

    public let kind: Kind
    /// The line written to the ignore file.
    public let pattern: String
    /// The file or folder in the repository it was made for, to find tracked files that it matches.
    public let scopePath: String
}

enum Gitignore {
    private static let slash: UnicodeScalar = "/"
    private static let special: Set<UnicodeScalar> = ["\\", "*", "?", "["]

    private static func text(_ scalars: some Sequence<UnicodeScalar>) -> String {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        return String(view)
    }

    /// A path as the text of a pattern: a backslash before `*`, `?`, `[` and `\`, before a `#` or `!` that begins the
    /// line, and before the spaces at the end, which git would drop. Nil for a name that a line cannot hold.
    static func escaped(_ path: String, atLineStart: Bool = true) -> String? {
        let scalars = Array(path.unicodeScalars)
        guard let first = scalars.first, !scalars.contains("\n"), !scalars.contains("\r") else {
            return nil
        }
        let words = scalars.count - scalars.reversed().prefix { $0 == " " }.count
        let isMark = atLineStart && (first == "#" || first == "!")
        let mark: [UnicodeScalar] = isMark ? ["\\"] : []
        let body = scalars[..<words].flatMap { scalar -> [UnicodeScalar] in
            special.contains(scalar) ? ["\\", scalar] : [scalar]
        }
        return text(mark + body) + String(repeating: "\\ ", count: scalars.count - words)
    }

    private static func trimmed(_ path: String) -> String {
        let scalars = Array(path.unicodeScalars)
        guard let first = scalars.firstIndex(where: { $0 != slash }),
            let last = scalars.lastIndex(where: { $0 != slash })
        else {
            return ""
        }
        return text(scalars[first...last])
    }

    /// "/path/to/file": only that one, from the top of the repository.
    static func filePattern(_ path: String) -> String? {
        escaped(trimmed(path), atLineStart: false).map { "/\($0)" }
    }

    /// "/folder/": it and everything in it.
    static func folderPattern(_ path: String) -> String? {
        escaped(trimmed(path), atLineStart: false).map { "/\($0)/" }
    }

    /// What follows the last dot of the name; none for "Makefile" and ".env".
    static func fileExtension(of path: String) -> String? {
        let name = Array(FilePath.split(trimmed(path)).name.unicodeScalars)
        guard let dot = name.lastIndex(of: "."), dot > 0, dot < name.count - 1 else {
            return nil
        }
        return text(name[(dot + 1)...])
    }

    /// "*.ext": in every folder.
    static func extensionPattern(_ path: String) -> String? {
        fileExtension(of: path).flatMap { escaped($0, atLineStart: false) }.map { "*.\($0)" }
    }

    /// A file gets itself, its folder unless that is the repository, and its extension; a folder gets itself.
    static func choices(for path: String, isDir: Bool) -> [IgnoreChoice] {
        let path = trimmed(path)
        guard !path.isEmpty else {
            return []
        }
        let choice = { (kind: IgnoreChoice.Kind, pattern: String?, scopePath: String) in
            pattern.map { IgnoreChoice(kind: kind, pattern: $0, scopePath: scopePath) }
        }
        if isDir {
            return [choice(.folder, folderPattern(path), path)].compactMap { $0 }
        }
        let folder = FilePath.split(path).directory
        return [
            choice(.file, filePattern(path), path),
            folder.isEmpty ? nil : choice(.folder, folderPattern(folder), folder),
            choice(.fileExtension, extensionPattern(path), path),
        ]
        .compactMap { $0 }
    }
}

/// The submenu Add to .gitignore of the Changes list and the Files panel (`src/lib/ignore/ignoreActions.ts`).
public struct IgnoreMenu: Hashable, Sendable {
    public static let label = "Add to .gitignore"
    public static let excludeLabel = "Add to .git/info/exclude"
    public static let editLabel = "Edit .gitignore"

    public let repoRoot: String
    public let choices: [IgnoreChoice]

    /// Nil for the repository itself, and for a name that no pattern can hold.
    init?(repoRoot: String, path: String, isDir: Bool) {
        let choices = Gitignore.choices(for: path, isDir: isDir)
        guard !choices.isEmpty else {
            return nil
        }
        self.repoRoot = repoRoot
        self.choices = choices
    }
}

enum IgnoreWords {
    static func added(_ outcome: IgnoreOutcome, pattern: String, to target: IgnoreTarget) -> String {
        outcome.added.isEmpty
            ? "\(pattern) is already in \(target.fileName)" : "Added \(pattern) to \(target.fileName)"
    }

    /// Tracked files stay tracked, whatever a pattern says.
    static func untrackQuestion(_ trackedPaths: [String]) -> ConfirmQuestion {
        let isOne = trackedPaths.count == 1
        let files = isOne ? trackedPaths[0] : "\(trackedPaths.count) tracked files"
        return ConfirmQuestion(
            title: "Remove from Git?",
            message: "Tracked files stay tracked: \(files) \(isOne ? "is" : "are") still in git. "
                + "Remove \(isOne ? "it" : "them") from git with git rm --cached? The files stay on disk, "
                + "and the removal is committed like any other change.",
            confirmLabel: "Remove from Git", isDanger: true)
    }

    static func untracked(_ trackedPaths: [String]) -> String {
        trackedPaths.count == 1
            ? "Removed \(trackedPaths[0]) from git" : "Removed \(trackedPaths.count) files from git"
    }
}
