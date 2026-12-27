/// The find bar of a scene's editor.
public struct SceneFind: Hashable, Decodable, Sendable {
    public let text: String
    public let isPattern: Bool
    /// Left out, the bar has no Replace row.
    public let replacement: String?

    public init(_ text: String, isPattern: Bool = false, replacement: String? = nil) {
        self.text = text
        self.isPattern = isPattern
        self.replacement = replacement
    }

    private enum Key: String, CodingKey {
        case text, regex, replacement
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        text = try values.decode(String.self, forKey: .text)
        isPattern = try values.decodeIfPresent(Bool.self, forKey: .regex) ?? false
        replacement = try values.decodeIfPresent(String.self, forKey: .replacement)
    }
}

/// How the editor of a scene shows its text.
public struct SceneCode: Hashable, Decodable, Sendable {
    /// Marked lines, counted from 1; `to` is the last one.
    public struct Mark: Hashable, Decodable, Sendable {
        public let from: Int
        public let to: Int
        public let kind: String

        public init(from: Int, to: Int, kind: String) {
            self.from = from
            self.to = to
            self.kind = kind
        }
    }

    /// The lines whose arrow is pressed, one after the other, counted from 1.
    public let folds: [Int]
    /// How many rows are above the view then.
    public let rows: Int
    /// Made-up ones, for this app only: the current one shows those of git.
    public let marks: [Mark]

    public init(folds: [Int] = [], rows: Int = 0, marks: [Mark] = []) {
        self.folds = folds
        self.rows = rows
        self.marks = marks
    }

    private enum Key: String, CodingKey {
        case folds, rows, marks
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        folds = try values.decodeIfPresent([Int].self, forKey: .folds) ?? []
        rows = try values.decodeIfPresent(Int.self, forKey: .rows) ?? 0
        marks = try values.decodeIfPresent([Mark].self, forKey: .marks) ?? []
    }
}
