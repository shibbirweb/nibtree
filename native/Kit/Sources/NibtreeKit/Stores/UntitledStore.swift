import Observation

/// The text of an Untitled tab (File > New File, `src/lib/views/files/UntitledView.svelte`). It is unsaved while there
/// is any text. A save asks for a place: in the workspace the tab becomes that file's, elsewhere it closes.
@MainActor
@Observable
public final class UntitledStore {
    public let path: String
    public let editor = OpenEditor()
    public private(set) var isSaving = false
    /// Why its text is not here. It is still kept.
    public private(set) var problem: String?

    private let host: EditorHost
    @ObservationIgnored private var isClosed = false
    @ObservationIgnored private var starting: Task<Void, Never>?

    init(path: String, host: EditorHost) {
        self.path = path
        self.host = host
        editor.onEdit = { [weak self] in self?.edited() }
        editor.onFocus = { [weak host] in host?.tabs.focus($0) }
    }

    /// Begins with what was kept, once however often it is asked for.
    @discardableResult
    func start() -> Task<Void, Never> {
        if let starting {
            return starting
        }
        let task = Task { [weak self] () -> Void in
            await self?.open()
        }
        starting = task
        return task
    }

    /// Tries again to read it.
    public func retry() async {
        await open()
    }

    private func open() async {
        var kept: String?
        do {
            kept = try await host.unsaved.copy(of: path)?.text
        } catch {
            if !isClosed {
                if problem == nil {
                    host.tell(.error, "Could not read the text of an Untitled tab", WorkspaceStore.message(error))
                }
                // Its tab counts as unsaved, so closing it asks.
                problem = "The text of this tab is kept, but could not be read."
            }
            return
        }
        guard !isClosed, editor.text == nil else {
            return
        }
        problem = nil
        let text = host.makeText(kept ?? "", path, editor)
        editor.show(text, host.settings.preferences)
        host.settle(editor, of: path)
        nameTab(text)
        // One that comes back in another group leaves the keyboard where it is.
        if let shown = host.tabs.shown, WorkspacePaths.isSame(shown, path) {
            editor.focus(in: host.tabs.groups.focused.id)
        }
    }

    private func edited() {
        guard !isClosed, let text = editor.text else {
            return
        }
        nameTab(text)
        if text.length > 0 {
            host.unsaved.schedule(path) { [weak self] in self?.editor.text?.text }
        }
    }

    private func nameTab(_ text: any EditorText) {
        host.unsaved.setTitle(of: path, from: text.start(UntitledTab.mostRead))
        host.tabs.setDirty(path, text.length > 0)
        if text.length == 0 {
            host.unsaved.discard([path])
        }
    }

    func position() -> TabPosition? {
        editor.text == nil ? nil : editor.position(last: host.tabs.position(of: path))
    }

    /// True when the text is in a file.
    @discardableResult
    public func save() async -> Bool {
        await start().value
        guard !isSaving, !isClosed, let text = editor.text else {
            return false
        }
        isSaving = true
        defer { isSaving = false }
        let startFolder = host.workspace.activeRepository?.root ?? host.workspace.folders.first?.root
        let name = UntitledTab.suggestedName(for: text.start(UntitledTab.mostRead))
        guard let target = await host.askWhere(startFolder, name), !isClosed else {
            return false
        }
        let folder = host.folder(of: target)
        let (targetName, directory) = (FilePath.split(target).name, FilePath.parent(of: target))
        let written = text.text
        do {
            _ = try await host.workspace.client.writeWorktreeFile(
                repoPath: folder ?? directory,
                filePath: folder.map { WorkspacePaths.relative(to: $0, target) } ?? targetName, content: written,
                eol: .lf)
        } catch {
            host.tell(.error, "Save failed", WorkspaceStore.message(error))
            return false
        }
        host.workspace.filesWritten([target])
        guard !isClosed else {
            return true
        }
        guard text.isSame(as: written) else {
            // Someone typed on while it was written: that is in no file, so the tab stays.
            host.tell(.success, "Saved \(targetName)", "What you typed since then is still in the Untitled tab.")
            return true
        }
        if folder != nil {
            host.tabs.replace(path, with: target)
            host.tell(.success, "Saved \(targetName)")
        } else {
            host.tabs.setDirty(path, false)
            await host.tabs.close([path])
            host.tell(
                .success, "Saved \(targetName)", "\(target) is outside the workspace, so its tab closed.")
        }
        return true
    }

    /// File > Revert: the whole text goes.
    public func revert() async {
        guard let text = editor.text, text.length > 0 else {
            return
        }
        let title = UntitledTab.title(of: text.start(UntitledTab.mostRead))
        let question = ConfirmQuestion(
            title: "Revert File", message: "Discard the text of \(title)?", confirmLabel: "Discard", isDanger: true)
        if await host.dialogs.confirm(question), !isClosed {
            text.apply([TextChange(from: 0, to: text.length, insert: "")])
        }
    }

    func close() {
        isClosed = true
        editor.close()
    }
}
