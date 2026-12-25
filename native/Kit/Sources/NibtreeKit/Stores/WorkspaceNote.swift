/// Something that went well, or that is good to know: a toast in the current app.
public struct WorkspaceNote: Hashable, Sendable {
    public enum Kind: Sendable {
        case info, success
    }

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
    /// The one place for what only informs. Nothing shows it until there are toasts (part 12): `onNote` is theirs.
    func tell(_ note: WorkspaceNote) {
        onNote(note)
    }
}
