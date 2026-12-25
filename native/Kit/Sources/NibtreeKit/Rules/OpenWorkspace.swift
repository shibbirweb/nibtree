/// A folder of the workspace and the repositories found in it, one around it included.
public struct WorkspaceFolder: Identifiable, Hashable, Sendable {
    public let root: String
    public let name: String
    public let repositoryRoots: [String]

    public var id: String { root }

    public init(root: String, name: String, repositoryRoots: [String] = []) {
        self.root = root
        self.name = name
        self.repositoryRoots = repositoryRoots
    }

    init(_ workspace: WorkspaceInfo) {
        self.init(root: workspace.root, name: workspace.name, repositoryRoots: workspace.repos.map(\.root))
    }
}

/// The folders a window has open together, and the workspace file they belong to (`OpenWorkspace` in
/// `src/lib/stores/repo.svelte.ts`).
public struct OpenWorkspace: Hashable, Sendable {
    public let folders: [WorkspaceFolder]
    public let file: String?

    /// The key of what `state.json` remembers of it, the same in the current app: the file, else its folders.
    public var id: String {
        file ?? folders.map(\.root).joined(separator: "\n")
    }

    /// The file's name, else the names of the first two folders and how many there are besides.
    public var name: String {
        if let file {
            return WorkspaceFileName.withoutSuffix(FilePath.split(file).name)
        }
        let names = folders.prefix(2).map(\.name).joined(separator: ", ")
        return folders.count > 2 ? "\(names) +\(folders.count - 2)" : names
    }

    /// Every repository of every folder once, parents before children, in the current app's order.
    static func union(_ lists: [[RepoInfo]]) -> [RepoInfo] {
        var known: Set<String> = []
        return lists.joined()
            .filter { known.insert($0.root).inserted }
            .sorted { $0.root.utf16.lexicographicallyPrecedes($1.root.utf16) }
    }
}

public enum WorkspaceFileName {
    /// The files the app opens: its own first, which it saves, then those from when the app was called Git Manager,
    /// and VS Code's (also in `src-tauri/src/workspace_file.rs`).
    public static let suffixes = [".nibtree-workspace", ".gitmanager-workspace", ".code-workspace"]

    /// The same without the dot, for the dialogs of macOS.
    public static var extensions: [String] { suffixes.map { String($0.dropFirst()) } }

    public static func isWorkspaceFile(_ path: String) -> Bool {
        suffixes.contains { path.hasSuffix($0) }
    }

    static func withoutSuffix(_ fileName: String) -> String {
        guard let suffix = suffixes.first(where: { fileName.hasSuffix($0) }) else {
            return fileName
        }
        return String(fileName.dropLast(suffix.count))
    }

    /// Where a save goes: a name without one of the suffixes gets ours.
    static func toSave(_ filePath: String) -> String {
        isWorkspaceFile(filePath) ? filePath : filePath + suffixes[0]
    }

    /// What the save dialog offers: the linked file, else one beside the first folder, named like the workspace with a
    /// "-" for what is no ASCII letter or digit, "_", "." or "-" (`pickAndSaveWorkspace`).
    public static func suggestion(for workspace: OpenWorkspace) -> (folder: String, name: String) {
        if let file = workspace.file {
            let (name, folder) = FilePath.split(file)
            return (folder.nonEmpty ?? "/", name)
        }
        var name = ""
        var isAfterOther = false
        for scalar in workspace.name.unicodeScalars {
            if isKept(scalar) {
                name.unicodeScalars.append(scalar)
                isAfterOther = false
            } else if !isAfterOther {
                // One for a whole run of others.
                name += "-"
                isAfterOther = true
            }
        }
        let folder = FilePath.split(workspace.folders.first?.root ?? "").directory
        return (folder.nonEmpty ?? "/", (name.nonEmpty ?? "workspace") + suffixes[0])
    }

    private static func isKept(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar {
        case "a"..."z", "A"..."Z", "0"..."9", "_", ".", "-": true
        default: false
        }
    }
}
