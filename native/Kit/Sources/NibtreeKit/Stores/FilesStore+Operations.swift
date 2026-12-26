/// Renames, moves, copies and the Trash (`src/lib/views/files/explorerOps.ts`). The core refuses everything outside of
/// the workspace folders; the tree, the clipboard and the file in the editor follow what it answers.
extension FilesStore {
    /// Runs an operation of the menu or of a key. Asked for again while it runs, or while its question is open, it does
    /// not run twice.
    public func run(_ op: FileOp, on targets: [TreeEntry]) async {
        let paths = FileOps.movablePaths(targets)
        switch op {
        case .cut, .copy:
            if !paths.isEmpty {
                clipboard.take(op == .cut ? .cut : .copy, paths)
            }
        case .copyPaths:
            copyText(targets.map(\.path).joined(separator: "\n"))
        case .newFile, .newFolder, .paste:
            guard let folder = FileOps.targetFolder(targets.first, fallback: singleRoot?.path) else {
                return
            }
            await once(op.rawValue) {
                if op == .paste {
                    await paste(into: folder)
                } else {
                    await createEntry(in: folder, isDir: op == .newFolder)
                }
            }
        case .duplicate: await once(op.rawValue) { await duplicate(paths) }
        case .rename:
            if let first = targets.first, targets.count == 1 {
                await once(op.rawValue) { await rename(first) }
            }
        case .trash:
            let hasFolder = FileOps.movable(targets).contains { entry in
                entry.isDir && paths.contains { WorkspacePaths.isSame($0, entry.path) }
            }
            await once(op.rawValue) { await trash(paths, hasFolder: hasFolder) }
        }
    }

    /// Rows of the tree were dropped on a folder, or on the top level when it is nil.
    public func drop(_ entryPaths: [String], on folder: TreeEntry?, copies: Bool) async {
        let dragged = Set(entryPaths.map { PathKey($0) })
        let paths = FileOps.movablePaths(shownEntries.filter { dragged.contains(PathKey($0.path)) })
        guard let target = folder?.path ?? singleRoot?.path, !paths.isEmpty else {
            return
        }
        await once("drop") {
            if copies {
                await copy(paths, into: target)
            } else {
                await move(paths, into: target, asks: true)
            }
        }
    }

    /// Files from Finder were dropped on a folder, or on the top level when it is nil: they are copied.
    public func receive(_ filePaths: [String], in folderPath: String?) async {
        guard let target = folderPath ?? singleRoot?.path, !filePaths.isEmpty else {
            return
        }
        await once("drop") { await copy(filePaths, into: target, areDropped: true) }
    }

    private func once(_ name: String, _ work: @MainActor () async -> Void) async {
        guard working.insert(name).inserted else {
            return
        }
        await work()
        working.remove(name)
    }

    /// Puts paths on the clipboard of macOS.
    public func copyText(_ text: String) {
        workspace.tell(
            host.copyText(text)
                ? WorkspaceNote(.success, "Copied to clipboard") : WorkspaceNote(.error, "Could not copy"))
    }

    // MARK: The operations

    /// True when it is done, or there was nothing to move.
    @discardableResult
    func move(_ sourcePaths: [String], into targetDir: String, asks: Bool) async -> Bool {
        let sources = TreeSelection.topLevel(sourcePaths.map { PathKey($0) }).map(\.path)
        switch DropCheck(sources, into: targetDir, copies: false) {
        case .nothingToDo: return true
        case .intoItself:
            workspace.tell(WorkspaceNote(.info, "A folder cannot move into itself"))
            return false
        case .fine: break
        }
        guard areSaved(sources) else {
            return false
        }
        let (client, session) = (workspace.client, workspace.session)
        do {
            // A name that is taken is told before the question, not after it.
            let clash = try await client.fileMoveClash(
                workspaceRoots: roots, sourcePaths: sources, targetDir: targetDir)
            if let clash {
                tell("Could not move", "\(clash) already exists in \(folderLabel(targetDir))")
                return false
            }
            if asks, host.asksBeforeMoving() {
                let what = sources.count == 1 ? FilePath.split(sources[0]).name : "\(sources.count) items"
                let isConfirmed = await host.dialogs.confirm(
                    ConfirmQuestion(
                        title: "Move",
                        message: "Move \(what) into \(folderLabel(targetDir))?\n\n"
                            + "Turn this question off in Settings, Layout.",
                        confirmLabel: "Move"))
                guard isConfirmed else {
                    host.focusTree()
                    return false
                }
            }
            guard areOpen(sources + [targetDir], in: session), areSaved(sources) else {
                return false
            }
            let moves = try await client.fileMove(workspaceRoots: roots, sourcePaths: sources, targetDir: targetDir)
            if !moves.isEmpty {
                await showMoved(moves, from: sources, in: session)
            }
            return true
        } catch {
            tell("Could not move", WorkspaceStore.message(error))
            if session == workspace.session {
                // Some may have moved before it failed.
                await reload(sources.map { FilePath.parent(of: $0) } + [targetDir])
                workspace.filesWritten(sources)
            }
            return false
        }
    }

    private func showMoved(_ moves: [WorkspacePaths.Move], from sources: [String], in session: Int) async {
        guard session == workspace.session else {
            return
        }
        let reopened = follow(moves)
        await showEntries(
            moves.map(\.to), alsoOpen: reopened, alsoRead: sources.map { FilePath.parent(of: $0) }, in: session)
        workspace.filesWritten(moves.flatMap { [$0.from, $0.to] })
    }

    /// `areDropped` is for files from Finder, which may lie anywhere.
    func copy(_ sourcePaths: [String], into targetDir: String, areDropped: Bool = false) async {
        let sources = TreeSelection.topLevel(sourcePaths.map { PathKey($0) }).map(\.path)
        guard DropCheck(sources, into: targetDir, copies: true) != .intoItself else {
            workspace.tell(WorkspaceNote(.info, "A folder cannot be copied into itself"))
            return
        }
        let (client, session) = (workspace.client, workspace.session)
        do {
            let created: [String]
            if areDropped {
                created = try await client.fileCopyIn(
                    workspaceRoots: roots, sourcePaths: sources, targetDir: targetDir)
            } else {
                created = try await client.fileCopy(workspaceRoots: roots, sourcePaths: sources, targetDir: targetDir)
            }
            await showCreated(created, in: session)
        } catch {
            tell("Could not copy", WorkspaceStore.message(error))
            if session == workspace.session {
                // Some may be copied before it failed.
                await reload([targetDir])
                workspace.filesWritten([targetDir])
            }
        }
    }

    /// Copies each entry next to itself. What was copied before one that fails stays, and is shown.
    private func duplicate(_ sourcePaths: [String]) async {
        var folders: [PathKey: [String]] = [:]
        var order: [PathKey] = []
        for sourcePath in sourcePaths {
            let folder = PathKey(FilePath.parent(of: sourcePath))
            if folders[folder] == nil {
                order.append(folder)
            }
            folders[folder, default: []].append(sourcePath)
        }
        let session = workspace.session
        var created: [String] = []
        do {
            for folder in order where areOpen([folder.path], in: session) {
                let copies = try await workspace.client.fileCopy(
                    workspaceRoots: roots, sourcePaths: folders[folder] ?? [], targetDir: folder.path)
                created += copies
            }
        } catch {
            tell("Could not duplicate", WorkspaceStore.message(error))
        }
        await showCreated(created, in: session)
    }

    private func showCreated(_ created: [String], in session: Int) async {
        guard !created.isEmpty, session == workspace.session else {
            return
        }
        await showEntries(created, in: session)
        workspace.filesWritten(created)
    }

    private func paste(into targetDir: String) async {
        // A folder that was taken out of the workspace takes its files along.
        let sources = clipboard.paths.filter { WorkspacePaths.folder(for: $0, in: workspace.folders) != nil }
        if sources.isEmpty {
            clipboard.clear()
        } else if clipboard.mode == .cut {
            let taken = clipboard.takes
            // Something else may be cut or copied while it moves.
            if await move(sources, into: targetDir, asks: false), clipboard.takes == taken {
                clipboard.clear()
            }
        } else {
            await copy(sources, into: targetDir)
        }
    }

    private func trash(_ entryPaths: [String], hasFolder: Bool) async {
        guard !entryPaths.isEmpty, areSaved(entryPaths) else {
            return
        }
        let session = workspace.session
        let what = entryPaths.count == 1
            ? "Move \(FilePath.split(entryPaths[0]).name) to the Trash?"
            : "Move \(entryPaths.count) items to the Trash? \(FileNames.list(entryPaths))."
        let isConfirmed = await host.dialogs.confirm(
            ConfirmQuestion(
                title: "Move to Trash",
                message: "\(what)\(hasFolder ? " Everything inside goes too." : "") "
                    + "You can put it back from the Trash.",
                confirmLabel: "Move to Trash", isDanger: true))
        guard isConfirmed else {
            host.focusTree()
            return
        }
        guard areOpen(entryPaths, in: session), areSaved(entryPaths) else {
            return
        }
        let next = TreeSelection.rowAfterRemoval(
            of: entryPaths.map { PathKey($0) }, in: shownEntries.map { PathKey($0.path) })
        do {
            try await workspace.client.fileTrash(workspaceRoots: roots, entryPaths: entryPaths)
        } catch {
            tell("Move to Trash failed", WorkspaceStore.message(error))
            if session == workspace.session {
                // Some may have gone before it failed.
                await reload(entryPaths.map { FilePath.parent(of: $0) })
                workspace.filesWritten(entryPaths)
            }
            return
        }
        guard session == workspace.session else {
            return
        }
        forget(entryPaths)
        selection = .only(next)
        await reload(entryPaths.map { FilePath.parent(of: $0) })
        workspace.filesWritten(entryPaths)
        host.focusTree()
    }
}
