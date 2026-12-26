extension FileStore {
    /// What is known of the file besides its text.
    public struct Details: Hashable, Sendable {
        public let isBinary: Bool
        public let isTooLarge: Bool
        public let size: Int
        public let eol: LineEnd

        init(_ content: FileContent) {
            isBinary = content.binary
            isTooLarge = content.tooLarge
            size = content.size
            eol = content.eol
        }

        public var isText: Bool { !isBinary && !isTooLarge }
    }

    /// What happened to the file on disk while the editor has edits.
    public enum Outside: Hashable, Sendable {
        case changed, deleted
    }

    public static let goneText = "This file no longer exists on disk."

    static func isMissing(_ error: any Error) -> Bool {
        WorkspaceStore.message(error).contains("(os error 2)")
    }

    /// The mark of the text that the edits were made on, which is kept with them.
    var base: String {
        if let otherBase {
            return otherBase
        }
        let mark = diskMark ?? EditorLines.mark(of: diskText)
        diskMark = mark
        return mark
    }

    /// Whether this is the text that the edits were made on.
    func isBase(_ content: String) -> Bool {
        otherBase.map { $0 == EditorLines.mark(of: content) } ?? EditorLines.isSame(content, diskText)
    }
}
