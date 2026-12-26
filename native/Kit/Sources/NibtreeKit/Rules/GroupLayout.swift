/// How the groups of a split editor sit (`src/lib/stores/groupLayout.ts`): a tree whose leaves are groups, and whose
/// splits divide their room side by side or one under the other.
public indirect enum GroupLayout: Equatable, Sendable {
    public enum Direction: String, Decodable, Sendable {
        case right, down
    }

    case group(Int)
    case split(Direction, ratio: Double, GroupLayout, GroupLayout)

    /// Past this the panes get too small for code.
    static let mostGroups = 8
    /// Each side of a split keeps at least this share of it.
    private static let ratios = 0.1...0.9
    private static let evenRatio = 0.5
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

    static func clamped(_ ratio: Double) -> Double {
        ratio.isFinite ? SettingValues.clamped(ratio, to: ratios) : evenRatio
    }

    // MARK: Changing

    /// A group's room in two: it keeps the first half, and the new group takes the second.
    func splitting(_ groupId: Int, with newId: Int, _ direction: Direction) -> GroupLayout {
        switch self {
        case .group(let id):
            return id == groupId ? .split(direction, ratio: Self.evenRatio, self, .group(newId)) : self
        case .split(let side, let ratio, let first, let second):
            return .split(
                side, ratio: ratio, first.splitting(groupId, with: newId, direction),
                second.splitting(groupId, with: newId, direction))
        }
    }

    /// Another ratio for the split at `path`: "0" or "1" for each step from the root.
    func settingRatio(_ ratio: Double, at path: Substring) -> GroupLayout {
        guard case .split(let direction, let old, let first, let second) = self else {
            return self
        }
        guard let step = path.first else {
            return .split(direction, ratio: Self.clamped(ratio), first, second)
        }
        let rest = path.dropFirst()
        return step == "0"
            ? .split(direction, ratio: old, first.settingRatio(ratio, at: rest), second)
            : .split(direction, ratio: old, first, second.settingRatio(ratio, at: rest))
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
            let ratio = data["ratio"]?.number.map { clamped($0) } ?? evenRatio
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
