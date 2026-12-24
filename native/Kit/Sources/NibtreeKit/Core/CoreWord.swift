/// A set of words the core sends that may grow: an enum whose last case is `unknown(String)`, so a word a newer core
/// adds never fails the whole reply.
public protocol CoreWord: Codable, Hashable, Sendable {
    /// Every case but `unknown`.
    static var known: [Self] { get }
    static func unknown(_ word: String) -> Self
    /// The word as it is in JSON.
    var word: String { get }
}

extension CoreWord {
    public init(word: String) {
        self = Self.known.first { $0.word == word } ?? Self.unknown(word)
    }

    public init(from decoder: any Decoder) throws {
        let word = try decoder.singleValueContainer().decode(String.self)
        self.init(word: word)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(word)
    }
}
