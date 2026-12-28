import Observation

/// A file that is open in the editor, one for all of its views (`src/lib/views/files/fileEditor.svelte.ts`). It knows
/// the text on disk, follows it, and says whether the editor holds another one. No edit is lost: what changes outside
/// never takes the place of edits, and a save asks before it writes over it.
@MainActor
@Observable
public final class FileStore {
    private enum Reason {
        case open
        /// Something may have changed.
        case refresh
        /// Whatever the editor holds goes.
        case revert
    }

    /// It follows a file that is renamed here.
    public private(set) var path: String
    public let editor = OpenEditor()
    /// Nil until the file is read.
    public internal(set) var details: Details?
    /// Why there is nothing to show.
    public private(set) var problem: String?
    /// Its unsaved text is kept but could not be read: nothing of it is lost, and it can be tried again.
    public private(set) var canRetry = false
    public internal(set) var outside: Outside?
    public internal(set) var isSaving = false
    public private(set) var isDirty = false

    let host: EditorHost
    /// The text on disk as this window last read or wrote it, and the version it had.
    @ObservationIgnored var diskText = "" {
        didSet { diskMark = nil }
    }
    @ObservationIgnored var diskMark: String?
    /// The mark of the text that the edits were made on, when that is not `diskText`: they were kept at the last start,
    /// and the file is another one since. Empty when nobody knows what it was.
    @ObservationIgnored var otherBase: String?
    @ObservationIgnored var version = ""
    /// Its tab closed: nothing that still runs changes anything.
    @ObservationIgnored private(set) var isClosed = false
    /// Counts what makes the answer to an older read useless.
    @ObservationIgnored var reads = 0
    /// How many reads are under way.
    @ObservationIgnored var reading = 0
    /// It changed while nobody looked, or while it was written.
    @ObservationIgnored var isStale = false
    @ObservationIgnored var autoSaving: Task<Void, Never>?
    /// An auto save that was asked for while another save ran. It is asked for again after that one.
    @ObservationIgnored var askedMeanwhile: AutoSave.Trigger?
    @ObservationIgnored var noting: Task<Void, Never>?
    /// The text on disk takes the place of the one here, which may move the caret.
    @ObservationIgnored private var isReloading = false
    @ObservationIgnored private var starting: Task<Void, Never>?
    @ObservationIgnored private let queue = ReadQueue()

    init(path: String, host: EditorHost) {
        self.path = path
        self.host = host
        editor.onEdit = { [weak self] in self?.edited() }
        editor.onMove = { [weak self] in self?.moved() }
        editor.onLeave = { [weak self] in
            Task { [weak self] in
                await self?.autoSave(.focus)
            }
        }
        editor.onFocus = { [weak host] in host?.tabs.focus($0) }
    }

    public var name: String { FilePath.split(path).name }

    /// A text that can be typed in and saved.
    public var isEditable: Bool { problem == nil && editor.text != nil && details?.isText == true }

    // MARK: Reading

    /// Reads the file, once however often it is asked for.
    @discardableResult
    func start() -> Task<Void, Never> {
        if let starting {
            return starting
        }
        let task = Task { [weak self] () -> Void in
            await self?.read(.open)
        }
        starting = task
        return task
    }

    /// The file may have changed: an unchanged one costs no read.
    func refresh() async {
        guard !isClosed, starting != nil else {
            return
        }
        guard !isSaving else {
            isStale = true
            return
        }
        isStale = false
        await queue.run("read") { [weak self] in
            await self?.read(.refresh)
        }
    }

    /// File > Revert: the text on disk again, after a question when edits go.
    public func revert() async {
        if isDirty {
            let question = ConfirmQuestion(
                title: "Revert File", message: "Discard your unsaved changes to \(name)?", confirmLabel: "Discard",
                isDanger: true)
            guard await host.dialogs.confirm(question), !isClosed else {
                return
            }
        }
        await read(.revert)
    }

    /// Tries again to read an unsaved text.
    public func retry() async {
        await read(.open)
    }

    private func read(_ reason: Reason) async {
        guard let folder = host.folder(of: path) else {
            return
        }
        reading += 1
        defer { reading -= 1 }
        reads += 1
        let turn = reads
        let known = reason == .refresh && details != nil ? version : nil
        do {
            let next = try await host.workspace.client.readWorktreeFile(
                repoPath: folder, filePath: WorkspacePaths.relative(to: folder, path), knownVersion: known)
            guard turn == reads, !isClosed else {
                return
            }
            if next.unchanged {
                (problem, outside) = (nil, otherBase == nil ? nil : .changed)
            } else if let text = editor.text {
                take(next, into: text, isRevert: reason == .revert)
            } else {
                await open(next, turn)
            }
        } catch {
            if turn == reads, !isClosed {
                fail(error, reason)
            }
        }
    }

    /// The first text of the editor: the one that was kept unsaved, else the file's.
    private func open(_ next: FileContent, _ turn: Int) async {
        let details = Details(next)
        var kept: UnsavedText?
        var unread: (any Error)?
        if details.isText {
            do {
                kept = try await host.unsaved.copy(of: path)
            } catch {
                unread = error
            }
        }
        guard turn == reads, !isClosed else {
            return
        }
        if let unread {
            keepUnread(unread)
            return
        }
        self.details = details
        (version, problem, outside, canRetry) = (next.version, nil, nil, false)
        guard details.isText else {
            return
        }
        diskText = EditorLines.normalized(next.content)
        if let kept, !EditorLines.isSame(kept.text, diskText), kept.base != base {
            (otherBase, outside) = (kept.base ?? "", .changed)
        }
        editor.show(host.makeText(kept?.text ?? diskText, path, editor), host.settings.preferences)
        host.settle(editor, of: path)
        host.tellPlace(of: self, isMoved: true)
        updateDirty()
    }

    /// The unsaved text stays where it is. Without an editor nothing writes over it, and the tab counts as unsaved, so
    /// closing it asks.
    private func keepUnread(_ error: any Error) {
        let message = WorkspaceStore.message(error)
        if !canRetry {
            host.tell(.error, "Could not read your unsaved changes to \(name)", message)
        }
        canRetry = true
        problem = "Your unsaved changes to this file are kept, but could not be read."
        host.tabs.setDirty(path, true)
    }

    /// The file changed under an open editor.
    private func take(_ next: FileContent, into text: any EditorText, isRevert: Bool) {
        let details = Details(next)
        let hasEdits = !isRevert && !text.isSame(as: diskText)
        guard details.isText else {
            if hasEdits {
                outside = .changed
                return
            }
            self.details = details
            (version, problem, outside, diskText) = (next.version, nil, nil, "")
            editor.close()
            host.tabs.setDirty(path, false)
            isDirty = false
            return
        }
        let content = EditorLines.normalized(next.content)
        let isOnlyTouched = hasEdits && isBase(content)
        if hasEdits, !isOnlyTouched, !text.isSame(as: content) {
            outside = .changed
            return
        }
        self.details = details
        (version, problem, outside) = (next.version, nil, nil)
        otherBase = nil
        // Before the text changes, which asks whether it is the one on disk.
        diskText = content
        if !isOnlyTouched, let change = ReloadChange.between(text.text, content) {
            isReloading = true
            text.reload(change)
            isReloading = false
        }
        updateDirty()
    }

    private func fail(_ error: any Error, _ reason: Reason) {
        let isMissing = Self.isMissing(error)
        if isMissing {
            host.places.gone(path)
        }
        if editor.text != nil, isDirty {
            if isMissing {
                outside = .deleted
            }
            if reason == .revert {
                host.tell(.error, "Could not revert \(name)", isMissing ? Self.goneText : WorkspaceStore.message(error))
            }
            return
        }
        canRetry = false
        let wasThere = reason == .refresh && details != nil
        problem = isMissing || wasThere ? Self.goneText : WorkspaceStore.message(error)
    }

    // MARK: Edits

    private func moved() {
        notePositionSoon()
        host.tellPlace(of: self, isMoved: isReloading)
    }

    private func edited() {
        updateDirty()
        if isDirty {
            keep()
            scheduleAutoSave()
        }
    }

    /// Unsaved is a text that differs from the one on disk: Undo back to it is saved again.
    func updateDirty() {
        guard !isClosed, let text = editor.text else {
            return
        }
        let isDifferent = !text.isSame(as: diskText)
        if isDifferent != isDirty {
            isDirty = isDifferent
        }
        host.tabs.setDirty(path, isDifferent)
        if !isDifferent {
            autoSaving?.cancel()
            if otherBase != nil {
                // The text on disk after all, whatever it was edited from.
                (otherBase, outside) = (nil, nil)
            }
            host.unsaved.discard([path])
        }
    }

    // MARK: The tab

    func follow(to newPath: String) {
        path = newPath
    }

    func close() {
        isClosed = true
        editor.close()
        autoSaving?.cancel()
        noting?.cancel()
    }
}
