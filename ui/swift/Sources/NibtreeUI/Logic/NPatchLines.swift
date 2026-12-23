/// One line of a patch and what it is: a file's header, a hunk's header, an added, a removed or an unchanged line.
public struct NPatchLine: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case file, hunk, added, deleted, context
    }

    public let kind: Kind
    public let text: String

    public init(_ kind: Kind, _ text: String) {
        self.kind = kind
        self.text = text
    }
}

/// A unified patch (git diff output) as lines with a kind: the web's `logic/patchLines.ts`. Read as bytes, since Swift
/// sees "\r\n" as one character that is not a newline, and a "+" with an accent after it as one that is not a "+".
enum NPatchLines {
    private static let newline = UInt8(ascii: "\n")
    private static let diffHeader = Array("diff --git ".utf8)
    private static let hunkHeader = Array("@@".utf8)
    private static let fileHeaders = [
        "diff --git ", "index ", "--- ", "+++ ", "new file mode", "deleted file mode", "similarity ", "rename ",
    ].map { Array($0.utf8) }

    /// Every line of a patch with its kind; a trailing newline adds no empty line. File headers count only between a
    /// file's "diff --git" line and its first hunk.
    static func split(_ patch: String) -> [NPatchLine] {
        if patch.isEmpty {
            return []
        }
        var texts = patch.utf8.split(separator: newline, omittingEmptySubsequences: false)
        if texts.last?.isEmpty == true {
            texts.removeLast()
        }
        var inHunk = false
        return texts.map { bytes in
            if bytes.starts(with: diffHeader) {
                inHunk = false
            } else if bytes.starts(with: hunkHeader) {
                inHunk = true
            }
            let text = String(decoding: bytes, as: UTF8.self)
            return NPatchLine(inHunk ? hunkKind(text) : kind(text), text)
        }
    }

    /// The kind of one patch line; file headers are checked first, since "--- a/x" also starts with "-".
    static func kind(_ text: String) -> NPatchLine.Kind {
        fileHeaders.contains { text.utf8.starts(with: $0) } ? .file : hunkKind(text)
    }

    /// The kind of a line inside a hunk, where "--- x" is a removed line "-- x", not a file header.
    private static func hunkKind(_ text: String) -> NPatchLine.Kind {
        if text.utf8.starts(with: hunkHeader) {
            return .hunk
        }
        switch text.utf8.first {
        case UInt8(ascii: "+"): return .added
        case UInt8(ascii: "-"): return .deleted
        default: return .context
        }
    }
}
