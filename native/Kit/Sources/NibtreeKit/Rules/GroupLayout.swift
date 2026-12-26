/// How the groups of a split editor sit, as a saved session holds it (`src/lib/stores/groupLayout.ts`): a tree whose
/// leaves are groups. Splitting and drawing come with part 18; until then it is only read, kept and written.
indirect enum GroupLayout: Equatable, Sendable {
    enum Direction: String, Sendable {
        case right, down
    }

    case group(Int)
    case split(Direction, ratio: Double, GroupLayout, GroupLayout)

    static let mostGroups = 8
    /// Deeper than that many groups need; a file changed by hand must not nest forever.
    private static let mostLevels = 16

    /// The groups from the left to the right and from the top down.
    var groupIds: [Int] {
        switch self {
        case .group(let groupId): [groupId]
        case .split(_, _, let first, let second): first.groupIds + second.groupIds
        }
    }

    /// Only these groups; a split that loses a side gives its room to the other. Nil when none is left.
    func keeping(_ kept: Set<Int>) -> GroupLayout? {
        switch self {
        case .group(let groupId):
            return kept.contains(groupId) ? self : nil
        case .split(let direction, let ratio, let first, let second):
            guard let left = first.keeping(kept) else {
                return second.keeping(kept)
            }
            guard let right = second.keeping(kept) else {
                return left
            }
            return .split(direction, ratio: ratio, left, right)
        }
    }

    func renamed(_ rename: (Int) -> Int) -> GroupLayout {
        switch self {
        case .group(let groupId): .group(rename(groupId))
        case .split(let direction, let ratio, let first, let second):
            .split(direction, ratio: ratio, first.renamed(rename), second.renamed(rename))
        }
    }

    /// Groups side by side, all with the same width.
    static func row(_ groupIds: [Int]) -> GroupLayout {
        guard let first = groupIds.first, groupIds.count > 1 else {
            return .group(groupIds.first ?? 0)
        }
        return .split(.right, ratio: 1 / Double(groupIds.count), .group(first), row(Array(groupIds.dropFirst())))
    }

    // MARK: The file

    /// A layout whose groups are 0 to `count - 1`, each once. Anything else is nil.
    init?(reading json: JSONValue?, count: Int) {
        guard let layout = Self.read(json, level: 0), layout.groupIds.sorted() == Array(0..<count) else {
            return nil
        }
        self = layout
    }

    private static func read(_ json: JSONValue?, level: Int) -> GroupLayout? {
        guard let data = json?.fields, level <= mostLevels else {
            return nil
        }
        switch data["kind"]?.text {
        case "group":
            return data["groupId"]?.number.flatMap { Int(exactly: $0) }.map { GroupLayout.group($0) }
        case "split":
            guard let direction = data["direction"]?.text.flatMap({ Direction(rawValue: $0) }),
                let first = read(data["first"], level: level + 1), let second = read(data["second"], level: level + 1)
            else {
                return nil
            }
            let ratio = data["ratio"]?.number.map { SettingValues.clamped($0, to: 0.1...0.9) } ?? 0.5
            return .split(direction, ratio: ratio, first, second)
        default:
            return nil
        }
    }

    var json: JSONValue {
        switch self {
        case .group(let groupId):
            .object(["kind": .string("group"), "groupId": .number(Double(groupId))])
        case .split(let direction, let ratio, let first, let second):
            .object([
                "kind": .string("split"), "direction": .string(direction.rawValue), "ratio": .number(ratio),
                "first": first.json, "second": second.json,
            ])
        }
    }
}
