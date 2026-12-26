/// A workspace or folder that was open before, for File > Open Recent and the header's menu
/// (`src/lib/views/recentEntries.ts`).
public struct RecentEntry: Hashable, Identifiable, Sendable {
    public let label: String
    public let hint: String
    /// What opens.
    public let content: WindowContent

    /// Its file, its folder or its folders: what `OpenWorkspace.id` says once it is open, so both have one color.
    public var id: String {
        content.workspaceFile ?? content.folderPaths.joined(separator: "\n")
    }

    /// One line for a menu of macOS, which has no room for a hint.
    public var menuText: String {
        content.workspaceFile == nil && content.folderPaths.count == 1 ? hint : "\(label) (\(hint))"
    }

    /// Workspace files, then several folders together, then single ones, without what is open now.
    public static func all(_ state: WindowState, besides open: OpenWorkspace?) -> [RecentEntry] {
        let openRoots = open?.folders.map(\.root) ?? []
        let files = state.recentWorkspaceFiles.filter { $0 != open?.file }.map { filePath in
            RecentEntry(
                label: WorkspaceFileName.withoutSuffix(FilePath.split(filePath).name), hint: "workspace file",
                content: WindowContent(folderPaths: [], workspaceFile: filePath))
        }
        let workspaces = state.recentWorkspaces.filter { $0 != openRoots }.map { folderPaths in
            let names = folderPaths.map(name)
            let more = names.count > 3 ? " +\(names.count - 3)" : ""
            return RecentEntry(
                label: names.prefix(3).joined(separator: ", ") + more, hint: "\(folderPaths.count) folders",
                content: WindowContent(folderPaths: folderPaths))
        }
        let folders = state.recentFolders.filter { [$0] != openRoots }.map { folderPath in
            RecentEntry(
                label: name(folderPath), hint: FilePath.short(folderPath),
                content: WindowContent(folderPaths: [folderPath]))
        }
        return files + workspaces + folders
    }

    private static func name(_ folderPath: String) -> String {
        FilePath.split(FilePath.withoutTrailingSlashes(folderPath)).name.nonEmpty ?? folderPath
    }
}
