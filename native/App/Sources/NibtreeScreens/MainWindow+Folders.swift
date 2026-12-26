import AppKit
import NibtreeKit
import UniformTypeIdentifiers

/// What the File menu and the header's menus do with folders and workspace files (`src/lib/views/repoPicker.ts`). The
/// questions of macOS come as sheets of the window.
extension MainWindow {
    func perform(_ action: HeaderMenuItem.Action) {
        switch action {
        case .newWindow: openNewWindow()
        case .openFolder: chooseFolder()
        case .openFolderInNewWindow: openFolderInNewWindow()
        case .openWorkspaceFile: chooseWorkspaceFile()
        case .addFolder: chooseFolderToAdd()
        case .saveWorkspace: saveWorkspaceAs()
        case .removeFolder(let folderRoot): Task { await store.removeFolder(root: folderRoot) }
        case .activate(let repoRoot): Task { await store.setActiveRepository(root: repoRoot) }
        case .scan: Task { await store.refresh() }
        case .close: closeFolder()
        case .openRecent(let content): open(recent: content)
        case .openRecentInNewWindow(let content): openContentInNewWindow(content)
        }
    }

    /// File > Open Folder...
    func chooseFolder() {
        askForFolder("Open Folder") { [weak self] folderPath in
            self?.open(folderPath: folderPath)
        }
    }

    public func open(folderPath: String) {
        Task {
            await opener.open(folderPath: folderPath)
        }
    }

    /// File > Open Recent
    func open(recent content: WindowContent) {
        Task {
            await store.open(content)
        }
    }

    /// File > Add Folder to Workspace...
    func chooseFolderToAdd() {
        askForFolder("Add Folder to Workspace") { [store] folderPath in
            Task {
                await store.addFolder(folderPath: folderPath)
            }
        }
    }

    /// File > Open Workspace from File...
    func chooseWorkspaceFile() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowedContentTypes = WorkspaceFileName.extensions.compactMap { UTType(filenameExtension: $0) }
        ask(panel, "Open Workspace from File") { [store] filePath in
            Task {
                await store.openWorkspaceFile(filePath: filePath)
            }
        }
    }

    /// File > Save Workspace As...
    func saveWorkspaceAs() {
        guard let workspace = store.workspace else {
            return
        }
        let suggestion = WorkspaceFileName.suggestion(for: workspace)
        let panel = NSSavePanel()
        panel.directoryURL = URL(fileURLWithPath: suggestion.folder, isDirectory: true)
        panel.nameFieldStringValue = suggestion.name
        panel.allowedContentTypes = WorkspaceFileName.extensions.prefix(1).compactMap { UTType(filenameExtension: $0) }
        ask(panel, "Save Workspace As") { [store] filePath in
            Task {
                await store.saveWorkspaceAs(filePath: filePath)
            }
        }
    }

    /// File > Close Folder
    func closeFolder() {
        guard texts.mustFinish else {
            store.closeWorkspace()
            return
        }
        Task {
            await store.leaveWorkspace()
        }
    }

    /// Asks for a folder; `message` says what for.
    func askForFolder(_ message: String, then use: @escaping @MainActor (String) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        ask(panel, message, then: use)
    }

    /// Asks where to save a text; nil when it was cancelled. The path is as the core writes it, without links on the
    /// way, so that a place in the workspace is known as one.
    func askWhere(folder: String?, name: String) async -> String? {
        guard attachedSheet == nil else {
            return nil
        }
        let panel = NSSavePanel()
        panel.message = "Save File"
        panel.nameFieldStringValue = name
        panel.isExtensionHidden = false
        panel.directoryURL = folder.map { URL(fileURLWithPath: $0, isDirectory: true) }
        guard await panel.beginSheetModal(for: self) == .OK, let chosen = panel.url else {
            return nil
        }
        return Self.realPath(of: chosen)
    }

    static func realPath(of file: URL) -> String {
        guard let folder = realpath(file.deletingLastPathComponent().path, nil) else {
            return file.path
        }
        defer { free(folder) }
        return WorkspacePaths.join(String(cString: folder), file.lastPathComponent)
    }

    /// Shows a panel as a sheet, one at a time. An open panel is a save panel too.
    private func ask(_ panel: NSSavePanel, _ message: String, then use: @escaping @MainActor (String) -> Void) {
        guard attachedSheet == nil else {
            return
        }
        panel.message = message
        panel.beginSheetModal(for: self) { response in
            if response == .OK, let chosen = panel.url {
                use(chosen.path)
            }
        }
    }
}
