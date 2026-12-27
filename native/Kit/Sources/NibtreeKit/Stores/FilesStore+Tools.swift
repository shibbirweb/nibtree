/// The writes of the MCP tools (`src/lib/mcp/fileTools.ts`). They ask nothing and say what is wrong to the agent, not
/// in the window, and neither the selection nor the keyboard moves. All else is as in the Files panel: tabs, the
/// clipboard and open folders follow, and a file with unsaved edits is refused.
extension FilesStore {
    // MARK: Before a write

    /// The place of an entry without links on the way, which has to be in an open folder. An entry that is a link
    /// itself is meant, not what it leads to, but one that leads out is refused too.
    func toolPath(_ path: String) throws -> String {
        guard !roots.isEmpty else {
            throw McpToolError("No folder is open in Nibtree")
        }
        let target = RealPath.ofPlace(path)
        let place = RealPath.isLink(path)
            ? WorkspacePaths.join(RealPath.ofPlace(FilePath.parent(of: path)), FilePath.split(path).name) : target
        guard isInFolder(target), isInFolder(place) else {
            throw McpToolError("Not inside an open workspace folder: \(path)")
        }
        return place
    }

    /// The path a file opens with: as it was given, like a click on its row, when that is in an open folder.
    func toolPath(toOpen path: String) throws -> String {
        let place = try toolPath(path)
        return isInFolder(path) ? path : place
    }

    private func isInFolder(_ path: String) -> Bool {
        WorkspacePaths.folder(for: path, in: workspace.folders) != nil
    }

    /// The folders of the workspace only take new files and copies.
    private func refuseRoots(_ entryPaths: [String], _ action: String) throws {
        let folder = workspace.folders.first { folder in
            entryPaths.contains { WorkspacePaths.isSame(folder.root, $0) }
        }
        if let folder {
            let name = FilePath.split(folder.root).name
            throw McpToolError("\(name) is a workspace folder and cannot be \(action)")
        }
    }

    /// Refuses entries with edits that are not saved, whatever way the path of a tab takes to them. Nothing may wait
    /// between this and the write.
    private func refuseUnsaved(_ entryPaths: [String]) throws {
        let under = Set(host.tabs.unsaved(entryPaths).map { PathKey($0) })
        let names = host.tabs.unsaved(roots)
            .filter { under.contains(PathKey($0)) || RealPath.isInside(entryPaths, $0) }
            .map { FilePath.split($0).name }
        guard let first = names.first else {
            return
        }
        throw McpToolError(
            names.count == 1
                ? "Save or revert \(first) first; it has unsaved changes (save_file saves it)"
                : "Save or revert \(names.count) files first; they have unsaved changes: "
                    + names.joined(separator: ", "))
    }

    private func outermost(_ entryPaths: [String]) -> [String] {
        TreeSelection.topLevel(entryPaths.map { PathKey($0) }).map(\.path)
    }

    // MARK: The writes

    /// Creates a file or a folder, with the folders on the way, and gives its path.
    func toolCreate(_ path: String, isDir: Bool) async throws -> String {
        let place = try toolPath(path)
        guard let folder = WorkspacePaths.folder(for: place, in: workspace.folders) else {
            throw McpToolError("Not inside an open workspace folder: \(path)")
        }
        let name = WorkspacePaths.relative(to: folder.root, place)
        guard !name.isEmpty else {
            throw McpToolError("\(path) is a workspace folder and exists already")
        }
        let session = workspace.session
        let created = try await workspace.client.fileCreate(
            workspaceRoots: roots, parentDir: folder.root, name: name, isDir: isDir)
        if session == workspace.session {
            await reload(FoldersToOpen.folders(from: folder.root, to: created))
            workspace.filesWritten([created])
        }
        return created
    }

    func toolRename(_ path: String, to newName: String) async throws -> WorkspacePaths.Move {
        // The file system counts bytes: "é" is two.
        guard newName.utf8.count <= FileNames.mostBytes else {
            throw McpToolError("\"newName\" is too long: a name holds at most \(FileNames.mostBytes) bytes")
        }
        let entryPath = try toolPath(path)
        try refuseRoots([entryPath], "renamed")
        guard !WorkspacePaths.isSame(newName, FilePath.split(entryPath).name) else {
            return WorkspacePaths.Move(from: entryPath, to: entryPath)
        }
        try refuseUnsaved([entryPath])
        let session = workspace.session
        let renamed = try await workspace.client.fileRename(
            workspaceRoots: roots, entryPath: entryPath, newName: newName)
        let move = WorkspacePaths.Move(from: entryPath, to: renamed)
        await followTool([move], in: session)
        return move
    }

    /// Gives the new paths.
    func toolCopy(_ paths: [String], into targetPath: String) async throws -> [String] {
        let sources = outermost(try paths.map { try toolPath($0) })
        let targetDir = RealPath.ofPlace(try toolPath(targetPath))
        guard DropCheck(sources, into: targetDir, copies: true) != .intoItself else {
            throw McpToolError("A folder cannot be copied into itself")
        }
        let session = workspace.session
        do {
            let created = try await workspace.client.fileCopy(
                workspaceRoots: roots, sourcePaths: sources, targetDir: targetDir)
            await readAgain([targetDir], written: created, in: session)
            return created
        } catch {
            // Some may be copied before it failed.
            await readAgain([targetDir], written: [targetDir], in: session)
            throw error
        }
    }

    /// Gives what moved; nil when everything is in that folder already.
    func toolMove(_ paths: [String], into targetPath: String) async throws -> [WorkspacePaths.Move]? {
        let sources = outermost(try paths.map { try toolPath($0) })
        let targetDir = RealPath.ofPlace(try toolPath(targetPath))
        try refuseRoots(sources, "moved")
        switch DropCheck(sources, into: targetDir, copies: false) {
        case .intoItself: throw McpToolError("A folder cannot move into itself")
        case .nothingToDo: return nil
        case .fine: break
        }
        try refuseUnsaved(sources)
        let session = workspace.session
        do {
            let moves = try await workspace.client.fileMove(
                workspaceRoots: roots, sourcePaths: sources, targetDir: targetDir)
            await followTool(moves, in: session)
            return moves
        } catch {
            // Some may have moved before it failed.
            let folders = sources.map { FilePath.parent(of: $0) } + [targetDir]
            await readAgain(folders, written: sources, in: session)
            throw error
        }
    }

    /// Moves entries to the Trash and gives their paths.
    func toolTrash(_ paths: [String]) async throws -> [String] {
        let entryPaths = outermost(try paths.map { try toolPath($0) })
        try refuseRoots(entryPaths, "moved to the Trash")
        try refuseUnsaved(entryPaths)
        let session = workspace.session
        let folders = entryPaths.map { FilePath.parent(of: $0) }
        do {
            try await workspace.client.fileTrash(workspaceRoots: roots, entryPaths: entryPaths)
        } catch {
            // Some may have gone before it failed.
            await readAgain(folders, written: entryPaths, in: session)
            throw error
        }
        if session == workspace.session {
            forget(entryPaths)
        }
        await readAgain(folders, written: entryPaths, in: session)
        return entryPaths
    }

    // MARK: After a write

    private func followTool(_ moves: [WorkspacePaths.Move], in session: Int) async {
        guard !moves.isEmpty, session == workspace.session else {
            return
        }
        let reopened = follow(moves)
        let folders = moves.flatMap { [FilePath.parent(of: $0.from), FilePath.parent(of: $0.to)] }
        await readAgain(folders + reopened, written: moves.flatMap { [$0.from, $0.to] }, in: session)
    }

    /// What was written after another workspace opened is not this one's to show.
    private func readAgain(_ folders: [String], written: [String], in session: Int) async {
        guard session == workspace.session else {
            return
        }
        await reload(folders)
        if !written.isEmpty {
            workspace.filesWritten(written)
        }
    }
}
