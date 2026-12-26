/// New File, New Folder and Rename (`src/lib/views/files/explorerNames.ts`), and what follows every write.
extension FilesStore {
    func createEntry(in parentDir: String, isDir: Bool) async {
        let label = folderLabel(parentDir)
        let names = FileNames(isNested: true, taken: names(in: parentDir), folderLabel: label, ignoresCase: true)
        let session = workspace.session
        let answer = await host.dialogs.prompt(
            PromptQuestion(
                title: isDir ? "New Folder" : "New File", label: "In \(label)",
                placeholder: isDir ? "Folder name, or a/b for nested folders" : "File name, or folder/file.ts",
                confirmLabel: "Create", validate: { names.problem(with: $0) }))
        guard let answer else {
            host.focusTree()
            return
        }
        guard areOpen([parentDir], in: session) else {
            return
        }
        let created: String
        do {
            created = try await workspace.client.fileCreate(
                workspaceRoots: roots, parentDir: parentDir, name: answer.text, isDir: isDir)
        } catch {
            tell(
                isDir ? "Could not create the folder" : "Could not create the file", WorkspaceStore.message(error))
            return
        }
        guard session == workspace.session else {
            return
        }
        await showEntries([created], alsoOpen: isDir ? [created] : [], in: session)
        workspace.filesWritten([created])
        if !isDir, session == workspace.session {
            openFile(created, true)
        }
    }

    func rename(_ entry: TreeEntry) async {
        guard !entry.isFolderRoot, !entry.deleted, areSaved([entry.path]) else {
            return
        }
        let parentDir = FilePath.parent(of: entry.path)
        let names = FileNames(
            isNested: false, taken: names(in: parentDir), folderLabel: folderLabel(parentDir), current: entry.name,
            ignoresCase: true)
        let session = workspace.session
        let answer = await host.dialogs.prompt(
            PromptQuestion(
                title: entry.isDir ? "Rename Folder" : "Rename File", label: "New name", initial: entry.name,
                selection: FileNames.selection(in: entry.name, isDir: entry.isDir), confirmLabel: "Rename",
                validate: { names.problem(with: $0) }))
        guard let answer, answer.text != entry.name else {
            host.focusTree()
            return
        }
        guard areOpen([entry.path], in: session), areSaved([entry.path]) else {
            return
        }
        do {
            let renamed = try await workspace.client.fileRename(
                workspaceRoots: roots, entryPath: entry.path, newName: answer.text)
            guard session == workspace.session else {
                return
            }
            let reopened = follow([WorkspacePaths.Move(from: entry.path, to: renamed)])
            await reload([parentDir] + reopened)
            workspace.filesWritten([entry.path, renamed])
            host.focusTree()
        } catch {
            tell("Could not rename \(entry.name)", WorkspaceStore.message(error))
        }
    }

    // MARK: Before a write

    /// The names on disk in a folder, as far as it was read.
    private func names(in dirPath: String) -> Set<String> {
        Set((tree.children[PathKey(dirPath)] ?? []).map(\.name))
    }

    /// A folder as messages name it: its path inside the workspace folder, or the workspace folder's name.
    func folderLabel(_ dirPath: String) -> String {
        guard let folder = WorkspacePaths.folder(for: dirPath, in: workspace.folders) else {
            return FilePath.split(dirPath).name
        }
        let path = WorkspacePaths.relative(to: folder.root, dirPath)
        return path.isEmpty ? folder.name : path
    }

    /// Whether the same workspace is open as in `session`, with the folders of these paths in it. Asked again after
    /// each question: nothing is written for a folder that was closed meanwhile.
    func areOpen(_ paths: [String], in session: Int) -> Bool {
        session == workspace.session
            && paths.allSatisfy { WorkspacePaths.folder(for: $0, in: workspace.folders) != nil }
    }

    /// False, with a message, when files among these entries have edits that are not saved.
    func areSaved(_ entryPaths: [String]) -> Bool {
        let names = host.tabs.unsaved(entryPaths).map { FilePath.split($0).name }
        guard let first = names.first else {
            return true
        }
        workspace.tell(
            names.count == 1
                ? WorkspaceNote(.info, "Save or revert \(first) first", detail: "It has unsaved changes.")
                : WorkspaceNote(
                    .info, "Save or revert \(names.count) files first", detail: names.joined(separator: ", ")))
        return false
    }

    func tell(_ title: String, _ detail: String) {
        workspace.tell(WorkspaceNote(.error, title, detail: detail))
    }

    // MARK: After a write

    /// Tabs, the clipboard, open folders and the selection follow entries to their new place. Returns the open folders
    /// that have to be read there.
    func follow(_ moves: [WorkspacePaths.Move]) -> [String] {
        host.tabs.follow(moves)
        clipboard.follow(moves)
        if let path = openedFile {
            openedFile = WorkspacePaths.moved(path, by: moves)
        }
        selection = selection.following(moves)
        return change { $0.apply(moves) }
    }

    /// The same for entries that went to the Trash.
    func forget(_ entryPaths: [String]) {
        host.tabs.close(entryPaths)
        clipboard.forget(entryPaths)
        if let path = openedFile, !WorkspacePaths.paths([path], under: entryPaths).isEmpty {
            openedFile = nil
        }
        change { $0.forget(entryPaths) }
    }

    /// Opens the folders down to new entries, and `alsoOpen`, and selects the entries; the last one comes into view.
    func showEntries(
        _ entryPaths: [String], alsoOpen: [String] = [], alsoRead: [String] = [], in session: Int
    ) async {
        var opened = alsoOpen
        var known: Set<PathKey> = []
        for entryPath in entryPaths where known.insert(PathKey(FilePath.parent(of: entryPath))).inserted {
            if let folder = WorkspacePaths.folder(for: entryPath, in: workspace.folders) {
                opened += FoldersToOpen.folders(from: folder.root, to: entryPath)
            }
        }
        change { $0.open(opened) }
        await reload(opened + alsoRead)
        guard session == workspace.session else {
            return
        }
        selection = .all(entryPaths.map { PathKey($0) })
        host.focusTree()
    }

    /// Reads the folders again, each once, that were read or are open.
    func reload(_ dirPaths: [String]) async {
        var known: Set<PathKey> = []
        await load(
            dirPaths.filter { dirPath in
                let key = PathKey(dirPath)
                return (tree.children[key] != nil || tree.expanded.contains(key)) && known.insert(key).inserted
            })
    }
}
