/// A part of a file's path over its text (`crumbsFor` in `src/lib/navBar/navBarModel.ts`).
public struct FileCrumb: Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        /// The workspace, when it has several folders.
        case workspace
        /// A folder of the workspace.
        case folder
        case directory, file
    }

    public let name: String
    /// Absolute; empty for the workspace.
    public let path: String
    public let kind: Kind
    /// It is the root of a repository.
    public let isRepository: Bool

    /// From the workspace down to a file, or to a folder with `isDirectory`. Without a path, and for one outside of
    /// every folder, down to the first folder.
    static func all(
        of filePath: String?, isDirectory: Bool = false, in folders: [WorkspaceFolder], workspaceName: String,
        repoRoots: [String]
    ) -> [FileCrumb] {
        guard let folder = filePath.flatMap({ WorkspacePaths.folder(for: $0, in: folders) }) ?? folders.first else {
            return []
        }
        let roots = Set(repoRoots.map { PathKey($0) })
        var crumbs: [FileCrumb] = []
        if folders.count > 1 {
            crumbs.append(FileCrumb(name: workspaceName, path: "", kind: .workspace, isRepository: false))
        }
        crumbs.append(
            FileCrumb(
                name: folder.name, path: folder.root, kind: .folder,
                isRepository: roots.contains(PathKey(folder.root))))
        guard let filePath, WorkspacePaths.isInside(folder.root, filePath) else {
            return crumbs
        }
        let parts = WorkspacePaths.relative(to: folder.root, filePath).utf8.split(separator: UInt8(ascii: "/"))
        var path = folder.root
        for (index, part) in parts.enumerated() {
            let name = String(decoding: part, as: UTF8.self)
            path = WorkspacePaths.join(path, name)
            let isFile = index == parts.count - 1 && !isDirectory
            crumbs.append(
                FileCrumb(
                    name: name, path: path, kind: isFile ? .file : .directory,
                    isRepository: !isFile && roots.contains(PathKey(path))))
        }
        return crumbs
    }
}

extension WorkspaceStore {
    func crumbs(of filePath: String?, isDirectory: Bool = false) -> [FileCrumb] {
        FileCrumb.all(
            of: filePath, isDirectory: isDirectory, in: folders, workspaceName: workspace?.name ?? "",
            repoRoots: repositories.map(\.root))
    }

    /// What git says of a file; nil for one without a change, or outside every repository.
    public func tone(of filePath: String) -> FileTone? {
        guard let location = WorkspacePaths.locate(filePath, in: repositories),
            let status = statuses[location.repository.root]
        else {
            return nil
        }
        return FileTones.tone(at: location.path, in: status.files)
    }
}
