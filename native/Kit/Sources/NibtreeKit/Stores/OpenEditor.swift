import Observation

/// The text of an open editor. The app's is a macOS text view that outlives the view around it, so another tab and back
/// keeps the caret, the scroll place and Undo. Places count in UTF-16 units. The text is asked for, never sent with
/// each key.
@MainActor
public protocol EditorText: AnyObject {
    var text: String { get }
    /// In units.
    var length: Int { get }
    /// The first units of it.
    func start(_ count: Int) -> String
    /// Unit by unit.
    func isSame(as text: String) -> Bool
    /// The lines with a caret, counted from 1.
    var caretLines: Set<Int> { get }
    /// Makes changes, which are in the order of the text, as one step to undo. The caret stays on its text.
    func apply(_ changes: [TextChange])
    /// The same for a change that comes from the disk: what is in view stays there. A view at the end of the text stays
    /// at its end, so a log that grows is followed.
    func reload(_ change: TextChange)
    /// Where the caret and the view are. A hidden editor has no view, and keeps the one of `last`.
    func position(last: TabPosition?) -> TabPosition
    func indent(as style: IndentStyle)
    /// Gives it the keyboard, once it is on the screen.
    func focus()
}

/// The editor of a tab. The app makes its text and tells it what happens there; the store of the file listens.
@MainActor
@Observable
public final class OpenEditor {
    /// Makes the text view of a tab: what it holds, the tab's path, and where the caret was the last time.
    public typealias MakeText = @MainActor (
        _ content: String, _ tabPath: String, _ position: TabPosition?, _ editor: OpenEditor
    ) -> any EditorText

    /// Nil until the file is read, and for one without a text to edit.
    public private(set) var text: (any EditorText)?
    public private(set) var place = EditorPlace()
    public private(set) var indent = IndentStyle()

    @ObservationIgnored var onEdit: () -> Void = {}
    @ObservationIgnored var onMove: () -> Void = {}
    @ObservationIgnored var onLeave: () -> Void = {}

    init() {}

    func show(_ text: any EditorText, _ preferences: Preferences) {
        self.text = text
        readIndent(preferences)
    }

    func close() {
        text = nil
        place = EditorPlace()
    }

    /// Looks at the text again, as when the settings changed.
    func readIndent(_ preferences: Preferences) {
        guard let text else {
            return
        }
        let style = IndentStyle(of: text.text, preferences)
        if style != indent {
            indent = style
        }
        text.indent(as: style)
    }

    // MARK: What the text view tells

    /// The text is another one, by a key, Undo or a change made here.
    public func edited() {
        onEdit()
    }

    /// The caret or the selection moved.
    public func moved(to place: EditorPlace) {
        if place != self.place {
            self.place = place
        }
        onMove()
    }

    public func scrolled() {
        onMove()
    }

    /// The keyboard went elsewhere.
    public func left() {
        onLeave()
    }
}

/// What the stores of the open files share: one for each window.
@MainActor
final class EditorHost {
    let workspace: WorkspaceStore
    let settings: SettingsStore
    let tabs: TabsStore
    let unsaved: UnsavedStore
    var dialogs = WindowDialogs()
    var makeText: OpenEditor.MakeText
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

    func tell(_ kind: WorkspaceNote.Kind, _ title: String, _ detail: String? = nil) {
        workspace.tell(WorkspaceNote(kind, title, detail: detail))
    }
}
