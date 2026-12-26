/// The folders that Select Opened File opens (`src/lib/views/files/locate.ts`).
public enum FoldersToOpen {
    /// Every folder from the workspace folder down to the file's own, the outermost first; none for a file outside.
    public static func folders(from folderRoot: String, to filePath: String) -> [String] {
        guard !WorkspacePaths.isSame(filePath, folderRoot), WorkspacePaths.isInside(folderRoot, filePath) else {
            return []
        }
        var folders: [String] = []
        var dirPath = FilePath.parent(of: filePath)
        while !WorkspacePaths.isSame(dirPath, folderRoot), WorkspacePaths.isInside(folderRoot, dirPath) {
            folders.append(dirPath)
            dirPath = FilePath.parent(of: dirPath)
        }
        return [folderRoot] + folders.reversed()
    }
}

/// Labels and targets of the Files panel's menu (`src/lib/views/files/reveal.ts`).
public enum RevealWords {
    /// By what the system calls its file manager.
    public static func label(platform: String) -> String {
        switch platform {
        case "Windows": "Reveal in File Explorer"
        case "Linux": "Open Containing Folder"
        default: "Reveal in Finder"
        }
    }

    /// A folder opens a terminal in itself, a file in the folder that holds it.
    public static func terminalFolder(for absolutePath: String, isDir: Bool) -> String {
        isDir ? absolutePath : FilePath.parent(of: absolutePath)
    }
}
