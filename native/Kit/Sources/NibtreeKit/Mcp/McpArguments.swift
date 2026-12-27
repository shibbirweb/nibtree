/// A tool that says no, in words an agent can act on.
public struct McpToolError: Error, Hashable, Sendable {
    public let message: String

    public init(_ message: String) {
        self.message = message
    }
}

/// What a call of a tool was given (`src/lib/mcp/args.ts`). The core checks nothing for the tools of a window, so every
/// value is checked here.
public struct McpArguments: Sendable {
    /// Lengths count as in the current app, in UTF-16 units.
    public static let mostText = 4096

    private let values: [String: JSONValue]

    /// Anything but an object counts as no arguments.
    public init(_ json: JSONValue?) {
        if case .object(let values)? = json {
            self.values = values
        } else {
            values = [:]
        }
    }

    /// The value of a key; nil also for null.
    public subscript(key: String) -> JSONValue? {
        values[key].flatMap { $0 == .null ? nil : $0 }
    }

    // MARK: Texts

    public func text(_ key: String, most: Int = mostText) throws -> String? {
        guard let value = self[key] else {
            return nil
        }
        guard case .string(let text) = value else {
            throw McpToolError("\"\(key)\" must be a string")
        }
        guard text.utf16.count <= most else {
            throw McpToolError("\"\(key)\" is longer than \(most) characters")
        }
        return text
    }

    public func neededText(_ key: String, most: Int = mostText) throws -> String {
        guard let text = try text(key, most: most), !text.isEmpty else {
            throw McpToolError("\"\(key)\" is required")
        }
        return text
    }

    /// One of these words.
    public func word(_ key: String, of words: [String]) throws -> String? {
        guard let value = self[key] else {
            return nil
        }
        guard case .string(let word) = value, words.contains(word) else {
            throw McpToolError("\"\(key)\" must be one of: \(words.joined(separator: ", "))")
        }
        return word
    }

    public func neededWord(_ key: String, of words: [String]) throws -> String {
        guard let word = try word(key, of: words) else {
            throw McpToolError("\"\(key)\" is required (one of: \(words.joined(separator: ", ")))")
        }
        return word
    }

    // MARK: Numbers and switches

    /// Numbers come as doubles: 3.0 is a whole one, 3.5 is not.
    public func whole(_ key: String, in range: ClosedRange<Int>) throws -> Int? {
        guard let value = self[key] else {
            return nil
        }
        guard case .number(let number) = value, number.isFinite, number.rounded() == number else {
            throw McpToolError("\"\(key)\" must be a whole number")
        }
        guard let whole = Int(exactly: number), range.contains(whole) else {
            throw McpToolError("\"\(key)\" must be between \(range.lowerBound) and \(range.upperBound)")
        }
        return whole
    }

    public func neededWhole(_ key: String, in range: ClosedRange<Int>) throws -> Int {
        guard let whole = try whole(key, in: range) else {
            throw McpToolError("\"\(key)\" is required")
        }
        return whole
    }

    public func flag(_ key: String) throws -> Bool? {
        guard let value = self[key] else {
            return nil
        }
        guard case .bool(let flag) = value else {
            throw McpToolError("\"\(key)\" must be true or false")
        }
        return flag
    }

    // MARK: Paths

    /// Nil also for an empty text.
    public func path(_ key: String) throws -> String? {
        guard let text = try text(key), !text.isEmpty else {
            return nil
        }
        return try Self.absolutePath(text, key)
    }

    public func neededPath(_ key: String) throws -> String {
        try Self.absolutePath(neededText(key), key)
    }

    /// Absolute paths, each once.
    public func neededPaths(_ key: String, most: Int = McpTools.mostPaths) throws -> [String] {
        guard let value = self[key] else {
            throw McpToolError("\"\(key)\" is required")
        }
        let noList = McpToolError("\"\(key)\" must be a list of absolute paths")
        guard case .array(let items) = value else {
            throw noList
        }
        guard !items.isEmpty else {
            throw McpToolError("\"\(key)\" needs at least one path")
        }
        guard items.count <= most else {
            throw McpToolError("\"\(key)\" takes at most \(most) paths")
        }
        var known: Set<PathKey> = []
        var paths: [String] = []
        for item in items {
            guard case .string(let text) = item, !text.isEmpty else {
                throw noList
            }
            let path = try Self.absolutePath(text, key)
            if known.insert(PathKey(path)).inserted {
                paths.append(path)
            }
        }
        return paths
    }

    /// An absolute path without "." and ".." parts, so that it cannot walk around the look at the open folders. A "/"
    /// at the end goes, and so does a second one in a row.
    static func absolutePath(_ text: String, _ key: String) throws -> String {
        let slash = UInt8(ascii: "/")
        let bytes = text.utf8
        guard bytes.first == slash, !bytes.contains(0), !bytes.contains(UInt8(ascii: "\\")) else {
            throw McpToolError("\"\(key)\" must be an absolute path")
        }
        let parts = bytes.split(separator: slash)
        guard !parts.contains(where: { $0.elementsEqual(".".utf8) || $0.elementsEqual("..".utf8) }) else {
            throw McpToolError("\"\(key)\" must not contain \".\" or \"..\" parts")
        }
        return "/" + parts.map { String(decoding: $0, as: UTF8.self) }.joined(separator: "/")
    }

    /// The start of a long text, and whether some of it is missing. No character is cut in half.
    static func capped(_ text: String, at most: Int) -> (text: String, isCut: Bool) {
        let units = text.utf16
        guard units.count > most else {
            return (text, false)
        }
        var start = Array(units.prefix(most))
        if let last = start.last, UTF16.isLeadSurrogate(last) {
            start.removeLast()
        }
        return (String(decoding: start, as: UTF16.self), true)
    }
}
