/// Something to tell: a toast and a line in the Notifications panel.
public struct WorkspaceNote: Hashable, Sendable {
    public typealias Kind = NotificationKind

    public let kind: Kind
    public let title: String
    public let detail: String?
    /// The repository's name, so that a list of them says where each one was.
    public let source: String?

    public init(_ kind: Kind, _ title: String, detail: String? = nil, source: String? = nil) {
        self.kind = kind
        self.title = title
        self.detail = detail
        self.source = source
    }
}

extension WorkspaceStore {
    /// The one place for what is told. `onNote` is the window's.
    func tell(_ note: WorkspaceNote) {
        onNote(note)
    }
}
