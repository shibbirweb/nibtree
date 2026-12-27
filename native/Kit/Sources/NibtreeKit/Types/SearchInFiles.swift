// Find in Files and Replace in Files (src-tauri/src/text_search.rs and its replace.rs).

public struct TextSearchOptions: Codable, Hashable, Sendable {
    public var matchCase: Bool
    public var wholeWords: Bool
    public var regex: Bool

    public init(matchCase: Bool = false, wholeWords: Bool = false, regex: Bool = false) {
        self.matchCase = matchCase
        self.wholeWords = wholeWords
        self.regex = regex
    }
}

/// A line with matches.
public struct TextLineMatch: Codable, Hashable, Sendable {
    /// From 1.
    public let line: Int
    /// Of the first match in the whole line, from 1, in UTF-16 units.
    public let column: Int
    /// The line, or a part of a long one around its first match.
    public let text: String
    /// Start and end of each match in `text`, in UTF-16 units.
    public let ranges: [[Int]]
}

/// All matching lines of a file.
public struct TextFileMatches: Codable, Hashable, Sendable {
    /// Absolute.
    public let path: String
    public let root: String
    public let relativePath: String
    public let lines: [TextLineMatch]
}

/// What a search found since its last message, and its counts so far.
public struct TextSearchBatch: Codable, Hashable, Sendable {
    public let files: [TextFileMatches]
    public let done: Bool
    /// Lines with a match.
    public let matches: Int
    public let filesMatched: Int
    public let filesSearched: Int
    /// The search stopped at its limit.
    public let more: Bool
    /// The pattern cannot be used.
    public let error: String?
}

/// Where Replace in Files replaces. No file and every file are easily mixed up in the core's list, so they are words.
public enum ReplaceTarget: Hashable, Sendable {
    case everyFile
    /// Only these, by the paths that the search gave them.
    case files([String])
}

public struct ReplaceRequest: Encodable, Hashable, Sendable {
    public let query: String
    public let options: TextSearchOptions
    public let replacement: String
    public let target: ReplaceTarget
    /// Files with unsaved edits, which are never written.
    public let skipPaths: [String]
    /// Only counts.
    public let preview: Bool

    private enum Key: String, CodingKey {
        case query, options, replacement, filePaths, skipPaths, preview
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: Key.self)
        try values.encode(query, forKey: .query)
        try values.encode(options, forKey: .options)
        try values.encode(replacement, forKey: .replacement)
        switch target {
        case .everyFile: try values.encodeNil(forKey: .filePaths)
        case .files(let paths): try values.encode(paths, forKey: .filePaths)
        }
        try values.encode(skipPaths, forKey: .skipPaths)
        try values.encode(preview, forKey: .preview)
    }
}

public struct ReplacedFile: Codable, Hashable, Sendable {
    /// Absolute.
    public let path: String
    public let root: String
    public let relativePath: String
    public let replacements: Int
}

public enum ReplaceSkipReason: CoreWord {
    case unsaved, link, readOnly
    case unknown(String)

    public static let known: [ReplaceSkipReason] = [.unsaved, .link, .readOnly]

    public var word: String {
        if case .unknown(let word) = self { word } else { "\(self)" }
    }
}

/// A file with matches that was left as it is.
public struct ReplaceSkippedFile: Codable, Hashable, Sendable {
    public let path: String
    public let relativePath: String
    public let reason: ReplaceSkipReason
    public let matches: Int
}

public struct ReplaceFailedFile: Codable, Hashable, Sendable {
    public let path: String
    public let relativePath: String
    public let message: String
}

/// What was replaced, or would be.
public struct ReplaceOutcome: Codable, Hashable, Sendable {
    public var files: [ReplacedFile] = []
    /// Matches in `files`. A line may have several.
    public var replacements = 0
    public var skipped: [ReplaceSkippedFile] = []
    public var failed: [ReplaceFailedFile] = []
    /// It was stopped: `files` are the ones done until then.
    public var cancelled = false
    public var preview = false
    /// The pattern cannot be used.
    public var error: String?

    public init() {}
}
