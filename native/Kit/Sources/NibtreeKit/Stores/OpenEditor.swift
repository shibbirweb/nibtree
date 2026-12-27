import Observation

/// The text of an open editor, one for all groups that show it. The app's is a macOS text that outlives the views
/// around it, so another tab and back keeps Undo. Places count in UTF-16 units. The text is asked for, never sent with
/// each key.
@MainActor
public protocol EditorText: AnyObject {
    var text: String { get }
    /// In units.
    var length: Int { get }
    var lineCount: Int { get }
    /// The first units of it.
    func start(_ count: Int) -> String
    /// Unit by unit.
    func isSame(as text: String) -> Bool
    /// Makes changes, which are in the order of the text, as one step to undo. Every caret stays on its text, and so
    /// does what is in view. With `followsEnd` a view at the end of the text stays at its end.
    func apply(_ changes: [TextChange], followsEnd: Bool)
    func indent(as style: IndentStyle)
    /// Makes a view of it for a group, with the caret at a place.
    func makePane(at position: TabPosition?, in editor: OpenEditor) -> any EditorPane
}

extension EditorText {
    public func apply(_ changes: [TextChange]) {
        apply(changes, followsEnd: false)
    }

    /// For a change that comes from the disk: a log that grows is followed.
    public func reload(_ change: TextChange) {
        apply([change], followsEnd: change.to == length)
    }
}

/// A view of a text in one group, with a caret and a scroll place of its own. It is there while the group has the tab,
/// also behind another one, so that both are the same when it shows again.
@MainActor
public protocol EditorPane: AnyObject {
    var place: EditorPlace { get }
    /// The lines of all its carets, counted from 1.
    var caretLines: Set<Int> { get }
    /// Where the caret and the view are. One that never showed has no view, and keeps the one of `last`.
    func position(last: TabPosition?) -> TabPosition
    /// Its carets and selections.
    var selection: EditorSelection { get }
    /// The text of its main selection.
    var selectedText: String { get }
    /// Puts the caret at a place, counted from 0, and scrolls its line to the middle.
    func show(line: Int, column: Int)
    /// It is in a window: a new one is there a moment after its tab shows.
    var isOnScreen: Bool { get }
    var hasKeyboard: Bool { get }
    /// The bar over it that finds and replaces has the keyboard.
    var hasKeyboardInFind: Bool { get }
    /// Gives it the keyboard, once it is on the screen.
    func focus()
    /// Runs a command of the Code menu at its carets.
    func run(_ command: CommandId)
    /// Its memory goes.
    func close()
}

/// The editor of a tab. The app makes its text and views and tells it what happens there; the store of the file
/// listens.
@MainActor
@Observable
public final class OpenEditor {
    /// Makes the text of a tab from what it holds.
    public typealias MakeText = @MainActor (
        _ content: String, _ tabPath: String, _ editor: OpenEditor
    ) -> any EditorText

    /// Nil until the file is read, and for one without a text to edit.
    public private(set) var text: (any EditorText)?
    /// Its views, by the ids of their groups.
    public private(set) var panes: [Int: any EditorPane] = [:]
    /// Where the caret is in the view that has the keyboard, or had it last.
    public private(set) var place = EditorPlace()
    public private(set) var indent = IndentStyle()

    /// The group of that view.
    @ObservationIgnored private(set) var activeGroup: Int?
    /// The view of this group takes the keyboard when it is made.
    @ObservationIgnored private var wantsKeyboard: (groupId: Int, claim: WindowKeyboard.Claim)?
    /// The window's, once a store has the editor.
    @ObservationIgnored var keyboard = WindowKeyboard()
    /// It could not have the keyboard, as something lay over the window.
    @ObservationIgnored var onRefused: () -> Void = {}
    @ObservationIgnored var onEdit: () -> Void = {}
    @ObservationIgnored var onMove: () -> Void = {}
    @ObservationIgnored var onLeave: () -> Void = {}
    @ObservationIgnored var onFocus: (_ groupId: Int) -> Void = { _ in }
    @ObservationIgnored var onNotice: (_ title: String, _ detail: String) -> Void = { _, _ in }

    init() {}

    func show(_ text: any EditorText, _ preferences: Preferences) {
        self.text = text
        readIndent(preferences)
    }

    func close() {
        for pane in panes.values {
            pane.close()
        }
        (panes, activeGroup, wantsKeyboard) = ([:], nil, nil)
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

    // MARK: The groups

    private var activePane: (any EditorPane)? { activeGroup.flatMap { panes[$0] } }

    /// The lines with a caret in any group, counted from 1.
    var caretLines: Set<Int> { panes.values.reduce(into: []) { $0.formUnion($1.caretLines) } }

    var keyboardPane: (any EditorPane)? { panes.values.first { $0.hasKeyboard } }

    var hasKeyboard: Bool { keyboardPane != nil }

    /// The view with the keyboard in its text or in its find bar.
    var findPane: (any EditorPane)? { keyboardPane ?? panes.values.first { $0.hasKeyboardInFind } }

    /// What is selected in the view used last; nil when the tab did not show yet.
    var selection: EditorSelection? { activePane?.selection }

    /// Where the caret and the view are, of the view used last.
    func position(last: TabPosition?) -> TabPosition? {
        activePane?.position(last: last) ?? last
    }

    /// The groups that have the tab, the ones that show it, and the one with the keyboard. A group that shows it gets a
    /// view, and one that lost the tab gives its own back. A tab that moved is in its new group where it was in the old
    /// one; in a second group it begins where it was used last.
    func settle(in holders: [Int], shownIn: [Int], focused: Int, last: TabPosition?) {
        guard let text else {
            return
        }
        let start = position(last: last)
        for (groupId, pane) in panes where !holders.contains(groupId) {
            pane.close()
            panes[groupId] = nil
        }
        for groupId in shownIn where panes[groupId] == nil {
            panes[groupId] = text.makePane(at: start, in: self)
        }
        if panes[focused] != nil, shownIn.contains(focused) {
            activeGroup = focused
        } else if activePane == nil {
            activeGroup = panes.keys.min()
        }
        readPlace()
        if let wanted = wantsKeyboard, panes[wanted.groupId] != nil {
            wantsKeyboard = nil
            focus(in: wanted.groupId, by: wanted.claim)
        }
    }

    /// Gives the view of a group the keyboard, now or when it is made.
    func focus(in groupId: Int) {
        if let pane = panes[groupId] {
            pane.focus()
        } else {
            wantsKeyboard = (groupId, keyboard.claim())
        }
    }

    /// Gives a view the keyboard that was claimed for it a while ago, unless a person types elsewhere now.
    func focus(in groupId: Int, by claim: WindowKeyboard.Claim) {
        if keyboard.allows(claim) {
            panes[groupId]?.focus()
        } else if keyboard.isCovered() {
            onRefused()
        }
    }

    private func readPlace() {
        let next = activePane?.place ?? EditorPlace()
        if next != place {
            place = next
        }
    }

    // MARK: What the text and its views tell

    /// The text is another one, by a key, Undo or a change made here.
    public func edited() {
        onEdit()
    }

    /// The caret or the selection of a view moved, or it scrolled.
    public func moved(_ pane: any EditorPane) {
        guard pane === activePane else {
            // Another group typed above it: nobody looks at this one's place.
            return
        }
        readPlace()
        onMove()
    }

    /// A view has the keyboard now, however it got it.
    public func focused(_ pane: any EditorPane) {
        if let groupId = panes.first(where: { $0.value === pane })?.key {
            onFocus(groupId)
        }
    }

    /// Something a person asked for in a view is not done, for this reason.
    public func tell(_ title: String, _ detail: String) {
        onNotice(title, detail)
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
    let keyboard = WindowKeyboard()
    /// The tab that did not get the keyboard while a popup was open: it does when that closes.
    var refused: PathKey?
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

    func tell(_ kind: WorkspaceNote.Kind, _ title: String, _ detail: String? = nil) {
        workspace.tell(WorkspaceNote(kind, title, detail: detail))
    }
}
