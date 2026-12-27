import Observation

/// The symbols of the text in an editor, with what is not saved in it. They are read once for each popup.
@MainActor
@Observable
final class EditorOutline {
    /// Longer texts are not sent: the core would not read them.
    static let longest = 8 * 1024 * 1024

    /// Nil until they are read.
    private(set) var result: OutlineResult?
    private(set) var error: String?

    /// Nil when the popup opened over no file with a text.
    private let filePath: String?
    @ObservationIgnored private weak var text: (any EditorText)?
    private let client: CoreClient
    @ObservationIgnored private var isAsked = false

    init(of text: (any EditorText)?, filePath: String?, client: CoreClient) {
        self.text = text
        self.filePath = text == nil ? nil : filePath
        self.client = client
    }

    var hasFile: Bool { filePath != nil }

    func read(onChange: @escaping () -> Void) {
        guard !isAsked, let filePath, let text else {
            return
        }
        isAsked = true
        guard text.length <= Self.longest else {
            result = OutlineResult(truncated: true)
            return
        }
        let words = text.text
        Task { [weak self, client] in
            do {
                self?.result = try await client.documentSymbols(filePath: filePath, text: words)
            } catch {
                self?.error = WorkspaceStore.message(error)
                self?.result = OutlineResult()
            }
            onChange()
        }
    }
}
