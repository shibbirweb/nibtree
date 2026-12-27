// Classes, functions and the like (src-tauri/src/symbols).

/// How far the index of a workspace's symbols is.
public struct SymbolSearchProgress: Codable, Hashable, Sendable {
    /// Files looked at so far.
    public let files: Int
    public let symbols: Int
    public let done: Bool
    /// There are more symbols than the index keeps.
    public let truncated: Bool

    public init(files: Int, symbols: Int, done: Bool, truncated: Bool) {
        self.files = files
        self.symbols = symbols
        self.done = done
        self.truncated = truncated
    }
}

/// Which symbols a query lists.
public enum SymbolScope: String, Codable, CaseIterable, Sendable {
    /// Classes, interfaces, structs and the like.
    case classes
    /// Everything but those.
    case members
    case all
}

public enum SymbolKind: CoreWord {
    case `class`, interface, trait, `struct`, `enum`, type, `protocol`, record, object, module
    case function, method, constant
    /// Of a Markdown text, only in an outline.
    case heading
    case unknown(String)

    public static let known: [SymbolKind] = [
        .class, .interface, .trait, .struct, .enum, .type, .protocol, .record, .object, .module, .function, .method,
        .constant, .heading,
    ]

    public var word: String {
        if case .unknown(let word) = self { word } else { "\(self)" }
    }
}

/// A symbol that the search found.
public struct SymbolSearchItem: Codable, Hashable, Sendable {
    public let name: String
    public let kind: SymbolKind
    /// The class it is in.
    public let container: String?
    /// Absolute.
    public let path: String
    /// The workspace folder it is in.
    public let root: String
    public let relativePath: String
    /// From 1. The column counts UTF-16 units.
    public let line: Int
    public let column: Int
    /// The code points of `name` that match, in their order, and those of `container`.
    public let indices: [Int]
    public let containerIndices: [Int]
    public let score: Int
}

/// The best symbols for a query, among those that are indexed so far.
public struct SymbolSearchResults: Codable, Hashable, Sendable {
    public let items: [SymbolSearchItem]
    /// Every symbol that matched.
    public let matched: Int
    public let files: Int
    public let symbols: Int
    public let done: Bool
    public let truncated: Bool
}

/// A symbol of one text.
public struct OutlineItem: Codable, Hashable, Sendable {
    public let name: String
    public let kind: SymbolKind
    public let container: String?
    /// From 1. The column counts UTF-16 units.
    public let line: Int
    public let column: Int
    public let depth: Int
}

public struct OutlineResult: Codable, Hashable, Sendable {
    public let items: [OutlineItem]
    /// The core reads this language, or it is Markdown.
    public let supported: Bool
    /// There are more, or the text was too large to read.
    public let truncated: Bool

    public init(items: [OutlineItem] = [], supported: Bool = true, truncated: Bool = false) {
        self.items = items
        self.supported = supported
        self.truncated = truncated
    }
}
