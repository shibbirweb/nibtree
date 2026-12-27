import Observation

/// The popups of a window that search: Quick Open, Search Everywhere and Recent Files. One is open at a time, and none
/// over a dialog.
@MainActor
@Observable
public final class WindowPopups {
    public enum Popup {
        case quickOpen(QuickOpen)
        case searchEverywhere(SearchEverywhere)
        case recentFiles(RecentFilesPopup)

        /// As the current app's tools call it.
        public var kind: String {
            switch self {
            case .quickOpen: "quickOpen"
            case .searchEverywhere: "fileSearch"
            case .recentFiles: "recentFiles"
            }
        }

        @MainActor
        public var title: String {
            switch self {
            case .quickOpen: "Quick Open"
            case .searchEverywhere: "Search"
            case .recentFiles(let popup): popup.title
            }
        }

        /// What it shows, for the tools.
        @MainActor
        public var details: [String: JSONValue] {
            switch self {
            case .quickOpen(let popup):
                ["typed": .string(popup.typed), "rows": .count(popup.list.entries.count)]
            case .searchEverywhere(let popup):
                [
                    "tab": .string(popup.tab.rawValue), "typed": .string(popup.query),
                    "rows": .count(popup.rows.count), "status": .string(popup.status),
                ]
            case .recentFiles(let popup): ["typed": .string(popup.query), "rows": .count(popup.rows.count)]
            }
        }
    }

    /// The editor that a popup opened over: the one with the keyboard, else the one of the tab on the screen.
    struct Target {
        weak var pane: (any EditorPane)?
        /// It had the keyboard, in its text or its find bar.
        let hadKeyboard: Bool
        let isInText: Bool
        let isWritable: Bool
        let caret: CaretInfo
    }

    /// The one that is open.
    public private(set) var current: Popup?
    public let recent: RecentFilesStore
    /// Changes with each popup that opens: the next one is another view.
    public private(set) var turn = 0

    private let texts: FilesInEditor
    private let sources: PopupSources
    /// Its view is in the window, also for a moment after it closed.
    @ObservationIgnored public var isDrawn = false
    /// Something in front of the window waits for an answer.
    @ObservationIgnored public var isCovered: () -> Bool = { false }
    @ObservationIgnored public var menuInputs: () -> MenuInputs = { MenuInputs() }
    /// Whether the window can do a command.
    @ObservationIgnored public var has: (CommandId) -> Bool = { _ in false }
    @ObservationIgnored private(set) var target: Target?
    /// Where double Shift left Search Everywhere, until the app ends.
    @ObservationIgnored private var lastTab = SearchTab.all
    @ObservationIgnored private var knownFolders: [String]?

    private var workspace: WorkspaceStore { texts.workspace }
    private var tabs: TabsStore { texts.tabs }
    private var settings: SettingsStore { texts.settings }

    public init(texts: FilesInEditor) {
        self.texts = texts
        recent = RecentFilesStore(tabs: texts.tabs)
        sources = PopupSources(texts: texts)
        followFolders()
    }

    /// Replaces in the files of the workspace, longer than a popup is open.
    public var replace: ReplaceInFiles { sources.replace }

    /// Keys that come now are for a popup that is not in the window yet.
    public var isOnItsWay: Bool { current != nil && !isDrawn }

    private var mayOpen: Bool { current == nil && !isCovered() }

    // MARK: Opening

    /// Go to File, or with ">" the Command Palette.
    public func openQuickOpen(_ typed: String = "") {
        guard mayOpen else {
            return
        }
        target = makeTarget()
        var inputs = menuInputs()
        inputs.editor.isFocused = target != nil
        inputs.editor.isInText = target?.isInText ?? false
        inputs.editor.isWritable = target.map { $0.isInText && $0.isWritable } ?? false
        let paths = SearchRow.recentPaths(shown: nil, recent: recent.list.paths, tabs: tabs.all.map(\.path))
        show(
            .quickOpen(
                QuickOpen(
                    typed, commands: CommandView.inPalette(inputs, custom: settings.customKeys, has: has),
                    recentCommands: settings.state.recentCommands,
                    recentFiles: SearchRow.rows(
                        of: QuickOpenList.recentOrder(paths, shown: tabs.shownFile), in: workspace.folders),
                    caret: target?.caret,
                    outline: EditorOutline(
                        of: texts.editor(of: tabs.shown)?.text, filePath: tabs.shownFile, client: workspace.client),
                    hasFolders: !workspace.folders.isEmpty, sources: sources)))
    }

    /// Search Everywhere on a tab, or without one where double Shift left it. It looks for the text that is selected in
    /// the editor with the keyboard, or for `text`. `isReplaceOpen` shows the Replace field of Text.
    public func openSearch(_ tab: SearchTab? = nil, for text: String? = nil, isReplaceOpen: Bool = false) {
        guard mayOpen, !workspace.folders.isEmpty else {
            return
        }
        let paths = SearchRow.recentPaths(
            shown: tabs.shownFile, recent: recent.list.paths, tabs: tabs.all.map(\.path))
        let selected = texts.editor(of: tabs.shown)?.findPane?.selectedText ?? ""
        show(
            .searchEverywhere(
                SearchEverywhere(
                    text ?? SearchTab.query(ofSelection: selected), tab: tab ?? lastTab, isEverywhere: tab == nil,
                    isReplaceOpen: isReplaceOpen, recent: SearchRow.rows(of: paths, in: workspace.folders),
                    sources: sources)))
    }

    /// Recent Files; while the setting is off the key says so.
    public func openRecentFiles() {
        guard mayOpen, !workspace.folders.isEmpty else {
            return
        }
        guard recent.isOn else {
            workspace.tell(
                WorkspaceNote(
                    .info, "Recent Files is off", detail: "Turn it on in Settings > Editor > Recent Files."))
            return
        }
        show(.recentFiles(RecentFilesPopup(recent, shown: tabs.shownFile, workspace: workspace)))
    }

    private func show(_ popup: Popup) {
        turn += 1
        current = popup
    }

    /// The popup closes, with or without a pick.
    public func close() {
        guard let closing = current else {
            return
        }
        if case .searchEverywhere(let popup) = closing, popup.isEverywhere {
            lastTab = popup.tab
        }
        current = nil
        sources.close()
        Task {
            await leave()
            texts.focusRefused()
        }
    }

    private func makeTarget() -> Target? {
        guard let editor = texts.editor(of: tabs.shown), let text = editor.text,
            let pane = editor.findPane ?? editor.panes[tabs.groups.focused.id]
        else {
            return nil
        }
        let place = pane.place
        return Target(
            pane: pane, hadKeyboard: editor.findPane != nil, isInText: !pane.hasKeyboardInFind,
            isWritable: menuInputs().editorFile?.isEditable ?? false,
            caret: CaretInfo(line: place.line, column: place.column, lineCount: text.lineCount))
    }

    /// Other folders are another index, and rows of the old ones lead nowhere.
    private func followFolders() {
        let folders = withObservationTracking {
            workspace.folders.map(\.root)
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.followFolders()
            }
        }
        if let known = knownFolders, known != folders {
            close()
        }
        knownFolders = folders
    }

    // MARK: What was picked

    /// Opens a file. `isPreview` opens it in the tab that the next one takes.
    public func open(_ filePath: String, at place: TextPlace?, isPreview: Bool = false, toSide: Bool = false) {
        Task {
            await leave()
            texts.open(filePath, at: place, pin: !isPreview, toSide: toSide)
        }
    }

    /// Opens a file of Recent Files. One that is gone leaves the list, and that is said. When the core does not answer
    /// the file opens, and its tab says what is wrong.
    public func openRecent(_ filePath: String, toSide: Bool) {
        Task {
            await leave()
            let isOpen = tabs.all.contains { WorkspacePaths.isSame($0.path, filePath) }
            if !isOpen, await tabs.isGone(filePath) {
                recent.remove(filePath)
                let name = FilePath.split(filePath).name
                workspace.tell(
                    WorkspaceNote(
                        .info, "File not found", detail: "\(name) no longer exists and was taken off Recent Files."))
            } else {
                texts.open(filePath, toSide: toSide)
            }
        }
    }

    /// Runs a command as if the popup had never been there: whoever had the keyboard has it again first, and a command
    /// of the editor gets the one the popup opened over. `work` runs it in the window.
    public func run(_ command: CommandId, with work: @escaping @MainActor (CommandId) -> Void) {
        if command != .commandsClearRecent {
            settings.update { $0.rememberCommand(command) }
        }
        Task { [target = self.target] in
            await leave()
            if let target, let pane = target.pane, target.hadKeyboard || command.isEditorCommand {
                await giveKeyboard(to: pane, isInFind: target.hadKeyboard && !target.isInText)
            }
            work(command)
        }
    }

    /// Moves the caret of the editor that the popup opened over, and gives it the keyboard.
    public func go(to place: TextPlace) {
        guard let pane = target?.pane else {
            return
        }
        Task {
            await leave()
            pane.show(line: place.line - 1, column: place.column - 1)
            await giveKeyboard(to: pane, isInFind: false)
        }
    }

    /// Waits until the popup's view is out of the window: it takes the keyboard with it when it goes.
    private func leave() async {
        for _ in 0..<100 where isDrawn {
            try? await Task.sleep(for: .milliseconds(5))
        }
    }

    /// Until it stays there, or a person is elsewhere: in another popup, or by a click.
    private func giveKeyboard(to pane: any EditorPane, isInFind: Bool) async {
        let claim = texts.keyboard.claim()
        for _ in 0..<30 where current == nil && texts.keyboard.allows(claim) {
            if isInFind ? pane.hasKeyboardInFind : pane.hasKeyboard {
                return
            }
            if !isInFind {
                pane.focus()
            }
            try? await Task.sleep(for: .milliseconds(10))
        }
    }
}
