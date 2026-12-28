/// What the stores of the open files share: one for each window.
@MainActor
final class EditorHost {
    let workspace: WorkspaceStore
    let settings: SettingsStore
    let tabs: TabsStore
    let unsaved: UnsavedStore
    var dialogs = WindowDialogs()
    let keyboard = WindowKeyboard()
    /// The tab that did not get the keyboard while a popup was open: it does when that closes.
    var refused: PathKey?
    var makeText: OpenEditor.MakeText
    /// Hears where the caret of the file on the screen is, for Back and Forward.
    var places = Places()
    /// A file that is on its way to a line: until it is there, its caret is nowhere someone was.
    private var arriving: (file: PathKey, turn: Int)?
    private var arrivals = 0
    /// Asks where to save a text: a folder to start in and a name; nil when it was cancelled.
    var askWhere: @MainActor (_ folder: String?, _ name: String) async -> String? = { _, _ in nil }

    init(
        workspace: WorkspaceStore, settings: SettingsStore, tabs: TabsStore, unsaved: UnsavedStore,
        makeText: @escaping OpenEditor.MakeText
    ) {
        self.workspace = workspace
        self.settings = settings
        self.tabs = tabs
        self.unsaved = unsaved
        self.makeText = makeText
    }

    /// The workspace folder of a file: it is read and written through that one.
    func folder(of filePath: String) -> String? {
        WorkspacePaths.folder(for: filePath, in: workspace.folders)?.root
    }

    /// Gives the groups that show a tab a view of its text, and takes back the ones that are not needed any more.
    func settle(_ editor: OpenEditor, of tabPath: String) {
        editor.onNotice = { [weak workspace] title, detail in
            workspace?.tell(WorkspaceNote(.info, title, detail: detail))
        }
        editor.keyboard = keyboard
        editor.onRefused = { [weak self] in self?.refused = PathKey(tabPath) }
        let groups = tabs.groups
        let holders = groups.holders(of: tabPath)
        let key = PathKey(tabPath)
        let shown = groups.groups.filter { $0.active.map { PathKey($0) } == key }.map(\.id)
        editor.settle(
            in: holders, shownIn: shown, focused: groups.focused.id, last: tabs.position(of: tabPath))
    }

    /// What Back and Forward hear of the files.
    struct Places {
        /// The caret of the file on the screen is at a line. `isMoved` is true when no person did it:
        /// the text came, or changed.
        var isAt: @MainActor (_ file: NavPlace.File, _ isMoved: Bool) -> Void = { _, _ in }
        /// A file is not on the disk any more.
        var gone: @MainActor (_ filePath: String) -> Void = { _ in }
        var followed: @MainActor (PathIndex<String>) -> Void = { _ in }
    }

    /// A file opens at a line. Give what it returns to `arrived`.
    func arrive(at filePath: String) -> Int {
        arrivals += 1
        arriving = (PathKey(filePath), arrivals)
        return arrivals
    }

    func isArriving(_ file: PathKey?) -> Bool { arriving.map { $0.file == file } ?? false }

    func arrived(_ turn: Int) {
        if arriving?.turn == turn {
            arriving = nil
        }
    }

    /// The caret of a file came to rest, if it is the one on the screen and the one with the caret there.
    func tellPlace(of file: FileStore, isMoved: Bool = false) {
        let key = PathKey(file.path)
        guard file.editor.text != nil, file.problem == nil, arriving?.file != key,
            file.editor.activeGroup == tabs.groups.focused.id, tabs.shownFile.map({ PathKey($0) }) == key
        else {
            return
        }
        places.isAt(NavPlace.File(file.path, line: file.editor.place.line - 1), isMoved)
    }

    func tell(_ kind: WorkspaceNote.Kind, _ title: String, _ detail: String? = nil) {
        workspace.tell(WorkspaceNote(kind, title, detail: detail))
    }
}
