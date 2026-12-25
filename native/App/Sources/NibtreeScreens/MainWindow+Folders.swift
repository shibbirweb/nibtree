import AppKit
import NibtreeKit
import UniformTypeIdentifiers

/// What the File menu and the header's menus do with folders and workspace files (`src/lib/views/repoPicker.ts`). The
/// questions of macOS come as sheets of the window.
extension MainWindow {
    func perform(_ action: HeaderMenuItem.Action) {
        switch action {
        case .newWindow: openNewWindow()
        case .openFolder: chooseFolder(nil)
        case .openFolderInNewWindow: openFolderInNewWindow()
        case .openWorkspaceFile: chooseWorkspaceFile(nil)
        case .addFolder: chooseFolderToAdd(nil)
        case .saveWorkspace: saveWorkspaceAs(nil)
        case .removeFolder(let folderRoot): Task { await store.removeFolder(root: folderRoot) }
        case .activate(let repoRoot): Task { await store.setActiveRepository(root: repoRoot) }
        case .scan: Task { await store.refresh() }
        case .close: closeFolder(nil)
        }
    }

    /// File > Open Folder...
    @objc public func chooseFolder(_ sender: Any?) {
        askForFolder("Open Folder") { [weak self] folderPath in
            self?.open(folderPath: folderPath)
        }
    }

    public func open(folderPath: String) {
        Task {
            await opener.open(folderPath: folderPath)
        }
    }

    /// File > Add Folder to Workspace...
    @objc public func chooseFolderToAdd(_ sender: Any?) {
        askForFolder("Add Folder to Workspace") { [store] folderPath in
            Task {
                await store.addFolder(folderPath: folderPath)
            }
        }
    }

    /// File > Open Workspace from File...
    @objc public func chooseWorkspaceFile(_ sender: Any?) {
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
    @objc public func saveWorkspaceAs(_ sender: Any?) {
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
    @objc public func closeFolder(_ sender: Any?) {
        store.closeWorkspace()
    }

    /// Asks for a folder; `message` says what for.
    func askForFolder(_ message: String, then use: @escaping @MainActor (String) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        ask(panel, message, then: use)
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
