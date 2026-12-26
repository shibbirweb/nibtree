/// What the tabs and the texts behind them have to do with each other.
extension TabsStore {
    @MainActor
    struct Editors {
        /// Other tabs are open, or another one shows.
        var changed: () -> Void = {}
        /// This group gets the keyboard: the text it shows, else its strip.
        var focus: (_ groupId: Int) -> Void = { _ in }
        /// These tabs closed, and what they held is thrown away.
        var closed: ([String]) -> Void = { _ in }
        /// The workspace goes with all of its tabs. Their texts are kept.
        var left: () -> Void = {}
        /// Files were renamed or moved.
        var followed: (PathIndex<String>) -> Void = { _ in }
        /// Where the caret of an open tab is now.
        var position: (String) -> TabPosition? = { _ in nil }
        /// A tab's name, when its path does not say it.
        var name: (String) -> String? = { _ in nil }
        /// The tabs of a workspace that just opened which have a text that was kept. `known` are the ones it had.
        var kept: (_ workspaceId: String, _ known: [String]) async -> [String] = { _, _ in [] }
        var opened: (_ workspaceId: String) -> Void = { _ in }
        /// The open workspace has another id.
        var renamed: (_ workspaceId: String) -> Void = { _ in }
        var mayLeave: () async -> Bool = { true }
        var touched: (TouchedFiles) -> Void = { _ in }
        /// Unsaved texts come back at the next start.
        var remembers: () -> Bool = { false }
    }

    func position(of tabPath: String) -> TabPosition? {
        positions[PathKey(tabPath)]
    }

    func note(_ position: TabPosition, of tabPath: String) {
        let key = PathKey(tabPath)
        if positions[key] != position, all.contains(where: { $0.key == key }) {
            positions[key] = position
            saveSoon()
        }
    }

    /// The places as they are now, before they are saved.
    func notePositions() {
        for tab in all {
            if let position = editors.position(tab.path) {
                positions[tab.key] = position
            }
        }
    }

    /// Whether a tab opens again at the next start: a file, or a text without one that is kept.
    func isSaved(_ tabPath: String) -> Bool {
        if TabKind.isFile(tabPath) {
            return true
        }
        let key = PathKey(tabPath)
        return editors.remembers() && TabKind(of: tabPath) == .untitled
            && all.contains { $0.key == key && $0.isDirty }
    }

    /// File > New File: an empty tab. Nil without a folder.
    @discardableResult
    public func newUntitled() -> String? {
        guard !workspace.folders.isEmpty else {
            return nil
        }
        let tabPath = UntitledTab.newPath()
        openOther(tabPath)
        return tabPath
    }

    /// A text without a file was saved as one, whose tab this is now.
    func replace(_ tabPath: String, with filePath: String) {
        var next = groups
        next.change(nil) { $0.replace(tabPath, with: filePath) }
        if next != groups {
            apply(next)
        }
    }

    /// Asks before the edits of these tabs are thrown away: false when they stay. `action` begins the question, as in
    /// "Close it".
    func confirmDiscard(_ unsaved: [EditorTab], _ action: String) async -> Bool {
        guard !unsaved.isEmpty else {
            return true
        }
        return await dialogs.confirm(question(about: unsaved, action))
    }

    func question(about unsaved: [EditorTab], _ action: String) -> ConfirmQuestion {
        let names = unsaved.map { editors.name($0.path) ?? TabTitle(of: $0.path).name }
        let message = names.count == 1
            ? "\(names[0]) has unsaved changes. \(action) and discard them?"
            : "\(names.count) files have unsaved changes (\(names.joined(separator: ", "))). "
                + "\(action) and discard the changes?"
        return ConfirmQuestion(title: "Unsaved Changes", message: message, confirmLabel: "Discard", isDanger: true)
    }
}
