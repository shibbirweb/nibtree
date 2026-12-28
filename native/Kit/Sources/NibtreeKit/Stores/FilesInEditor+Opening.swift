/// Opening a file at a line, for a popup, a tool and whoever else goes to a place (`openFileAt` in
/// `src/lib/stores/navigation.svelte.ts`).
extension FilesInEditor {
    /// Why a file does not show its text.
    enum ShowProblem: Error {
        /// Another tab is on the screen by now.
        case isElsewhere
        /// The tab says this in place of a text.
        case hasNoText(String)
        case isLoading

        var words: String {
            switch self {
            case .isElsewhere: "The file did not open (another tab came to the front in the app)"
            case .hasNoText(let words): "The file is not shown as text. Its tab says: \(words)"
            case .isLoading: "The file is still loading; try again in a moment"
            }
        }
    }

    /// How long a file may take to come: less than the core waits for a tool's answer.
    static let showLimit = Duration.seconds(20)

    /// Shows a file and returns once its text is on the screen with the caret at a place, one past the end of the text
    /// at its end. It has the keyboard then, if `takesKeyboard` and nobody types elsewhere by that time
    /// (`WindowKeyboard`). `toSide` opens it in the other group.
    @discardableResult
    func show(
        _ filePath: String, at place: TextPlace?, pin: Bool = true, toSide: Bool = false,
        within limit: Duration = showLimit, takesKeyboard: () -> Bool = { true }
    ) async throws -> EditorPlace {
        let claim = keyboard.claim()
        let end = ContinuousClock.now + limit
        host.refused = nil
        let arrival = place.map { _ in host.arrive(at: filePath) }
        defer {
            if let arrival {
                host.arrived(arrival)
                tellPlace()
            }
        }
        // It was gone when it was looked at last, or is another one now: a line is one of the new text.
        let isOld = file(at: filePath).map { $0.isStale || $0.problem != nil } ?? false
        if toSide {
            tabs.openToSide([filePath])
        } else {
            tabs.openFile(filePath, pin: pin)
        }
        let isShown = { @MainActor [tabs = self.tabs] in
            tabs.shownFile.map { WorkspacePaths.isSame($0, filePath) } ?? false
        }
        guard isShown() else {
            throw ShowProblem.isElsewhere
        }
        // Nothing here waits for the disk itself, which may hang: whoever goes elsewhere ends it at once.
        var looking: OpenEnded<Void>?
        if let file = file(at: filePath) {
            file.start()
            if isOld {
                looking = OpenEnded { await file.refresh() }
            }
        }
        let groupId = tabs.groups.focused.id
        let isReady = { @MainActor [looking] in
            (looking == nil || looking?.value != nil)
                && (self.shownInstead(of: filePath) != nil
                    || self.editor(of: filePath)?.panes[groupId]?.isOnScreen == true)
        }
        while isShown(), !isReady(), ContinuousClock.now < end {
            try await Task.sleep(for: .milliseconds(10))
        }
        guard isShown() else {
            throw ShowProblem.isElsewhere
        }
        if isReady(), let words = shownInstead(of: filePath) {
            throw ShowProblem.hasNoText(words)
        }
        guard isReady(), let editor = editor(of: filePath), let pane = editor.panes[groupId], pane.isOnScreen else {
            throw ShowProblem.isLoading
        }
        if let place {
            pane.show(line: place.line - 1, column: place.column - 1)
        }
        if takesKeyboard() {
            editor.focus(in: groupId, by: claim)
        }
        return pane.place
    }

    /// Tells Back and Forward where the caret of the file on the screen is.
    func tellPlace() {
        if let shown = tabs.shownFile, let file = file(at: shown) {
            host.tellPlace(of: file)
        }
    }

    /// A popup closed: the tab that came to the screen under it has the keyboard now, if nobody else does.
    func focusRefused() {
        guard let refused = host.refused, !keyboard.isCovered() else {
            return
        }
        host.refused = nil
        if keyboard.holder() == nil, tabs.shown.map({ PathKey($0) }) == refused {
            tabs.editors.focus(tabs.groups.focused.id)
        }
    }

    /// Opens a file that someone picked: it gets the keyboard, at a place if one is given. What stands in the way its
    /// tab says itself.
    public func open(_ filePath: String, at place: TextPlace? = nil, pin: Bool = true, toSide: Bool = false) {
        Task {
            _ = try? await show(filePath, at: place, pin: pin, toSide: toSide)
        }
    }
}
