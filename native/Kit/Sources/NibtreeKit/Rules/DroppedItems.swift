/// Files and folders that were dropped on the welcome screen, which the current app does not take: one folder opens,
/// several open as one workspace, and a workspace file opens as such. What cannot open is named.
public struct DroppedItems: Equatable, Sendable {
    /// Nil when nothing of it can open.
    public let content: WindowContent?
    /// The message about what is left; nil when all of it opens.
    public let refusal: String?

    /// Folders go before a workspace file, whose own folders would take their place.
    public init(folderPaths: [String], filePaths: [String]) {
        var left = filePaths
        if !folderPaths.isEmpty {
            content = WindowContent(folderPaths: folderPaths)
        } else if let index = left.firstIndex(where: { WorkspaceFileName.isWorkspaceFile($0) }) {
            content = WindowContent(folderPaths: [], workspaceFile: left.remove(at: index))
        } else {
            content = nil
        }
        switch left.count {
        case 0: refusal = nil
        case 1:
            let name = FilePath.split(left[0]).name
            refusal = WorkspaceFileName.isWorkspaceFile(name) ? "\(name) was not opened" : "\(name) is not a folder"
        default: refusal = "\(left.count) of the dropped items were not opened"
        }
    }
}
