import Foundation

/// The color that git's status gives a file in the Files panel, and a folder by what is in it.
public enum FileTone: Int, Hashable, Sendable {
    // The stronger ones come later: a folder takes the strongest.
    case deleted, added, modified, conflict
}

/// The status letter of a changed file.
public struct FileMark: Hashable, Sendable {
    public let tone: FileTone
    /// U, A, M, D, R, T or C.
    public let letter: String
    /// The staged and the unstaged state in words.
    public let title: String
}

/// What git's status says in the Files panel (`src/lib/views/files/tones.ts`).
enum FileTones {
    static func tone(of file: FileStatus) -> FileTone {
        if file.conflicted {
            return .conflict
        }
        if isDeleted(file) {
            return .deleted
        }
        if file.unstaged == .untracked || (file.staged == .added && file.unstaged == nil) {
            return .added
        }
        return .modified
    }

    /// The tone of one file, by its path in the repository: by its bytes, else as git writes it on a Mac (`look`).
    static func tone(
        at path: String, in files: [FileStatus], composesNames: Bool = RepoTones.isMac
    ) -> FileTone? {
        let names = [path] + (composesNames ? [path.precomposedStringWithCanonicalMapping] : [])
        for name in names {
            if let file = files.first(where: { WorkspacePaths.isSame($0.path, name) }) {
                return tone(of: file)
            }
        }
        return nil
    }

    private static func isDeleted(_ file: FileStatus) -> Bool {
        file.unstaged == .deleted || (file.staged == .deleted && file.unstaged == nil)
    }

    /// The work tree wins over the index, as it is what the file looks like now.
    private static func letter(of file: FileStatus) -> String {
        if file.conflicted {
            return "C"
        }
        if let unstaged = file.unstaged, unstaged == .untracked || unstaged == .deleted {
            return letter(unstaged)
        }
        return letter(file.staged ?? file.unstaged ?? .modified)
    }

    private static func letter(_ kind: ChangeKind) -> String {
        switch kind {
        case .added: "A"
        case .modified, .unknown: "M"
        case .deleted: "D"
        case .renamed: "R"
        case .typechange: "T"
        case .untracked: "U"
        }
    }

    private static func word(_ kind: ChangeKind) -> String {
        kind == .typechange ? "type changed" : kind.word
    }

    private static func title(of file: FileStatus) -> String {
        if file.conflicted {
            return "Conflicted"
        }
        var parts: [String] = []
        if let staged = file.staged {
            parts.append("\(word(staged)) (staged)")
        }
        if let unstaged = file.unstaged {
            parts.append(unstaged == .untracked ? "untracked" : "\(word(unstaged)) (not staged)")
        }
        if let origPath = file.origPath {
            parts.append("from \(origPath)")
        }
        let text = parts.joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    static func marks(_ files: [FileStatus]) -> [PathKey: FileMark] {
        var marks: [PathKey: FileMark] = [:]
        for file in files {
            marks[PathKey(file.path)] = FileMark(tone: tone(of: file), letter: letter(of: file), title: title(of: file))
        }
        return marks
    }

    /// The tone of every changed file, and of every folder above one the strongest in it.
    static func tones(_ files: [FileStatus]) -> [PathKey: FileTone] {
        var tones: [PathKey: FileTone] = [:]
        for file in files {
            let tone = tone(of: file)
            var path = file.path[...]
            // A folder that has this tone or a stronger one already: then so has every folder above it.
            while tones[PathKey(String(path))].map({ $0.rawValue < tone.rawValue }) ?? true {
                tones[PathKey(String(path))] = tone
                guard let slash = path.utf8.lastIndex(of: UInt8(ascii: "/")), slash > path.startIndex else {
                    break
                }
                path = path[..<slash]
            }
        }
        return tones
    }

    /// The files that are gone from the work tree, by their folder; empty for the top.
    static func deletedByFolder(_ files: [FileStatus]) -> [PathKey: [PathKey]] {
        var folders: [PathKey: [PathKey]] = [:]
        for file in files where isDeleted(file) && !file.conflicted {
            folders[PathKey(FilePath.split(file.path).directory), default: []].append(PathKey(file.path))
        }
        return folders
    }
}

/// Tones, marks and deleted files of one repository, by absolute paths.
struct RepoTones: Sendable {
    var tones: [PathKey: FileTone] = [:]
    var marks: [PathKey: FileMark] = [:]
    var deleted: [PathKey: [PathKey]] = [:]
    var root = ""
    /// On a Mac the disk may hold "é" as two characters, as Finder writes it, while git tells it as one
    /// (`core.precomposeunicode`). Two files cannot differ in only that there; elsewhere they can.
    var composesNames = RepoTones.isMac

    #if os(macOS)
        static let isMac = true
    #else
        static let isMac = false
    #endif

    /// What git says of a path of the disk: by its bytes, else as git would write it.
    func look<Value>(_ values: KeyPath<RepoTones, [PathKey: Value]>, _ path: String) -> Value? {
        if let value = self[keyPath: values][PathKey(path)] {
            return value
        }
        guard composesNames, path.utf8.contains(where: { $0 >= 0x80 }), WorkspacePaths.isInside(root, path) else {
            return nil
        }
        // Not the repository's own path, which is as the disk has it.
        let inside = WorkspacePaths.relative(to: root, path).precomposedStringWithCanonicalMapping
        return self[keyPath: values][PathKey(WorkspacePaths.join(root, inside))]
    }
}

extension RepoTones {
    init(_ files: [FileStatus], repoRoot: String, composesNames: Bool = RepoTones.isMac) {
        let absolute = files.compactMap { file -> FileStatus? in
            // A repository inside this one shows up here as an untracked "folder/".
            if file.path.utf8.last == UInt8(ascii: "/") {
                return nil
            }
            return FileStatus(
                path: WorkspacePaths.join(repoRoot, file.path),
                origPath: file.origPath.map { WorkspacePaths.join(repoRoot, $0) }, staged: file.staged,
                unstaged: file.unstaged, conflicted: file.conflicted, submodule: file.submodule)
        }
        self.init(
            tones: FileTones.tones(absolute), marks: FileTones.marks(absolute),
            deleted: FileTones.deletedByFolder(absolute), root: repoRoot, composesNames: composesNames)
    }
}

/// What the Files panel looks up for each row in every repository of the workspace. The same answers as all files in
/// one list would give: a folder has the strongest tone, and the mark of a later repository wins.
public struct WorkspaceTones: Sendable {
    let repos: [RepoTones]

    public func tone(of path: String) -> FileTone? {
        repos.compactMap { $0.look(\.tones, path) }.max { $0.rawValue < $1.rawValue }
    }

    public func mark(of path: String) -> FileMark? {
        repos.reversed().lazy.compactMap { $0.look(\.marks, path) }.first
    }

    func deleted(in dirPath: String) -> [PathKey] {
        repos.flatMap { $0.look(\.deleted, dirPath) ?? [] }
    }
}
