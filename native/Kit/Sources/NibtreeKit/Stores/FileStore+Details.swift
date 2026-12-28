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

    /// What the tab says in place of a text; nil while it is read, and for one that is shown.
    public var shownInstead: String? {
        if let problem {
            return problem
        }
        guard let details, !details.isText else {
            return nil
        }
        return details.isTooLarge
            ? "This file is too large to open here (\(FileSize.text(details.size)))."
            : "Binary file (\(FileSize.text(details.size))), not shown."
    }

    static func isMissing(_ error: any Error) -> Bool {
        WorkspaceStore.message(error).contains("(os error 2)")
    }

    /// Nothing is lost when its text and views go: it is there again as the disk has it.
    var canSleep: Bool {
        editor.text != nil && problem == nil && outside == nil && !canRetry && !isDirty && !isSaving && reading == 0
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

    /// Writes the text to where the next start finds it, a moment later.
    func keep() {
        host.unsaved.schedule(path, base: { [weak self] in self?.base }) { [weak self] in self?.editor.text?.text }
    }

    // MARK: The place

    func notePositionSoon() {
        noting?.cancel()
        noting = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            if !Task.isCancelled, let self, let position = self.position {
                self.host.tabs.note(position, of: self.path)
            }
        }
    }

    /// Where the caret and the view are now.
    var position: TabPosition? {
        editor.text == nil ? nil : editor.position(last: host.tabs.position(of: path))
    }
}
