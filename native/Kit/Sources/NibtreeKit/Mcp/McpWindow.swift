/// A window as its tools see it: its stores, and what only the app can do.
@MainActor
public final class McpWindow {
    /// What lies over the window.
    public struct Dialog {
        /// "question:confirm" or "keyboardShortcuts", as `openDialog` in `src/lib/mcp/appState.ts` says it.
        public let kind: String
        public let title: String?
        /// More of what it shows.
        let details: [String: JSONValue]
        /// Nil for a question, which only the user answers.
        let close: (@MainActor () -> Void)?

        public init(
            kind: String, title: String?, details: [String: JSONValue] = [:], close: (@MainActor () -> Void)? = nil
        ) {
            self.kind = kind
            self.title = title
            self.details = details
            self.close = close
        }
    }

    let workspace: WorkspaceStore
    let settings: SettingsStore
    let tabs: TabsStore
    let texts: FilesInEditor
    let files: FilesStore
    let dialogs: WindowDialogs

    /// The app's window, for the tools that only the app has.
    public weak var host: AnyObject?
    /// What the menu bar's state is worked out from.
    public var menuInputs: () -> MenuInputs = { MenuInputs() }
    /// Whether the window can do a command, in any state.
    public var has: (CommandId) -> Bool = { _ in false }
    public var run: (CommandId) -> Void = { _ in }
    /// What lies over it besides its questions.
    public var dialogOfApp: () -> Dialog? = { nil }
    /// What is drawn for the setting "System".
    public var isDark: () -> Bool = { false }
    /// Whether this is the window that acts on a request for all of them.
    public var isFirst: () -> Bool = { true }

    public init(files: FilesStore, texts: FilesInEditor, dialogs: WindowDialogs) {
        workspace = files.workspace
        settings = texts.settings
        tabs = texts.tabs
        self.texts = texts
        self.files = files
        self.dialogs = dialogs
    }

    /// The dialog on top; a question comes first.
    var dialog: Dialog? {
        guard let question = dialogs.active else {
            return dialogOfApp()
        }
        let kind: String
        switch question.kind {
        case .confirm: kind = "confirm"
        case .prompt: kind = "prompt"
        case .choose: kind = "choose"
        case .pick: kind = "pick"
        }
        var details: [String: JSONValue] = [:]
        if case .confirm(let question) = question.kind {
            details["message"] = .string(question.message)
        }
        return Dialog(kind: "question:\(kind)", title: question.title, details: details)
    }

    // MARK: Waiting

    /// Looks again and again until it is so, or the time is up.
    func wait(_ limit: Duration, until isSo: @MainActor () -> Bool) async throws -> Bool {
        let end = ContinuousClock.now + limit
        while !isSo() {
            guard ContinuousClock.now < end else {
                return false
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        return true
    }

    /// Runs work that may ask the user something: nil once a question waits, which can take longer than a tool may.
    /// The work goes on then, and does what the answer says.
    func unlessAsked<Result: Sendable>(
        _ work: @escaping @MainActor @Sendable () async -> Result
    ) async throws -> Result? {
        let asked = dialogs.askedCount
        let outcome = Outcome<Result>()
        Task {
            outcome.result = await work()
        }
        while outcome.result == nil, dialogs.askedCount == asked {
            try await Task.sleep(for: .milliseconds(5))
        }
        return outcome.result
    }

    @MainActor
    private final class Outcome<Result: Sendable> {
        var result: Result?
    }
}
