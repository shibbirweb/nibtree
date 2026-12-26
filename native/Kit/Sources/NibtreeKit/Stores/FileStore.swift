import Observation

/// A file that is open in the editor, one for all of its views (`src/lib/views/files/fileEditor.svelte.ts`). It knows
/// the text on disk, follows it, and says whether the editor holds another one. No edit is lost: what changes outside
/// never takes the place of edits, and a save asks before it writes over it.
@MainActor
@Observable
public final class FileStore {
    /// What is known of the file besides its text.
    public struct Details: Hashable, Sendable {
        public let isBinary: Bool
        public let isTooLarge: Bool
        public let size: Int
        public let eol: LineEnd

        init(_ content: FileContent) {
            isBinary = content.binary
            isTooLarge = content.tooLarge
            size = content.size
            eol = content.eol
        }

        public var isText: Bool { !isBinary && !isTooLarge }
    }

    /// What happened to the file on disk while the editor has edits.
    public enum Outside: Hashable, Sendable {
        case changed, deleted
    }

    private enum Reason {
        case open
        /// Something may have changed.
        case refresh
        /// Whatever the editor holds goes.
        case revert
    }

    public static let goneText = "This file no longer exists on disk."

    /// It follows a file that is renamed here.
    public private(set) var path: String
    public let editor = OpenEditor()
    /// Nil until the file is read.
    public internal(set) var details: Details?
    /// Why there is nothing to show.
    public private(set) var problem: String?
    public internal(set) var outside: Outside?
    public internal(set) var isSaving = false
    public private(set) var isDirty = false

    let host: EditorHost
    /// The text on disk as this window last read or wrote it, and the version it had.
    @ObservationIgnored var diskText = ""
    @ObservationIgnored var version = ""
    /// Its tab closed: nothing that still runs changes anything.
    @ObservationIgnored private(set) var isClosed = false
    /// Counts what makes the answer to an older read useless.
    @ObservationIgnored var reads = 0
    /// It changed while nobody looked, or while it was written.
    @ObservationIgnored var isStale = false
    @ObservationIgnored var autoSaving: Task<Void, Never>?
    @ObservationIgnored private var noting: Task<Void, Never>?
    @ObservationIgnored private var starting: Task<Void, Never>?
    @ObservationIgnored private let queue = ReadQueue()

    init(path: String, host: EditorHost) {
        self.path = path
        self.host = host
        editor.onEdit = { [weak self] in self?.edited() }
        editor.onMove = { [weak self] in self?.notePositionSoon() }
        editor.onLeave = { [weak self] in
            Task { [weak self] in
                await self?.autoSave(.focus)
            }
        }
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

    private func read(_ reason: Reason) async {
        guard let folder = host.folder(of: path) else {
            return
        }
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
                (problem, outside) = (nil, nil)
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
        var kept: String?
        if details.isText {
            kept = await host.unsaved.text(of: path)
        }
        guard turn == reads, !isClosed else {
            return
        }
        self.details = details
        (version, problem, outside) = (next.version, nil, nil)
        guard details.isText else {
            return
        }
        diskText = EditorLines.normalized(next.content)
        let text = host.makeText(kept ?? diskText, path, host.tabs.position(of: path), editor)
        editor.show(text, host.settings.preferences)
        updateDirty()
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
        if hasEdits, !EditorLines.isSame(content, diskText), !text.isSame(as: content) {
            outside = .changed
            return
        }
        self.details = details
        (version, problem, outside) = (next.version, nil, nil)
        let isOnlyTouched = hasEdits && EditorLines.isSame(content, diskText)
        // Before the text changes, which asks whether it is the one on disk.
        diskText = content
        if !isOnlyTouched, let change = ReloadChange.between(text.text, content) {
            text.reload(change)
        }
        updateDirty()
    }

    private func fail(_ error: any Error, _ reason: Reason) {
        let isMissing = Self.isMissing(error)
        if editor.text != nil, isDirty {
            if isMissing {
                outside = .deleted
            }
            if reason == .revert {
                host.tell(.error, "Could not revert \(name)", isMissing ? Self.goneText : WorkspaceStore.message(error))
            }
            return
        }
        let wasThere = reason == .refresh && details != nil
        problem = isMissing || wasThere ? Self.goneText : WorkspaceStore.message(error)
    }

    static func isMissing(_ error: any Error) -> Bool {
        WorkspaceStore.message(error).contains("(os error 2)")
    }

    // MARK: Edits

    private func edited() {
        updateDirty()
        if isDirty {
            host.unsaved.schedule(path) { [weak self] in self?.editor.text?.text }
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
            host.unsaved.discard([path])
        }
    }

    // MARK: The place

    private func notePositionSoon() {
        noting?.cancel()
        noting = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            if !Task.isCancelled, let self, let position = self.position {
                self.host.tabs.note(position, of: self.path)
            }
        }
    }

    /// Where the caret and the view are now.
    var position: TabPosition? {
        editor.text?.position(last: host.tabs.position(of: path))
    }

    // MARK: The tab

    func follow(to newPath: String) {
        path = newPath
    }

    func close() {
        isClosed = true
        autoSaving?.cancel()
        noting?.cancel()
    }
}
