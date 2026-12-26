/// A part of the editor area, in fractions of its width and height.
public struct GroupRect: Equatable, Sendable {
    public var x = 0.0
    public var y = 0.0
    public var width = 1.0
    public var height = 1.0

    public init(x: Double = 0, y: Double = 0, width: Double = 1, height: Double = 1) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    fileprivate func halves(_ direction: GroupLayout.Direction, _ ratio: Double) -> (GroupRect, GroupRect) {
        var (first, second) = (self, self)
        switch direction {
        case .right:
            first.width = width * ratio
            second.x = x + first.width
            second.width = width - first.width
        case .down:
            first.height = height * ratio
            second.y = y + first.height
            second.height = height - first.height
        }
        return (first, second)
    }
}

/// The line between the two sides of a split.
public struct GroupSplitter: Equatable, Identifiable, Sendable {
    /// Each side keeps at least this many points.
    public static let leastSize = 120.0

    /// Names the split: "0" or "1" for each step from the root.
    public let path: String
    public let direction: GroupLayout.Direction
    public let ratio: Double
    /// The room of the whole split.
    public let rect: GroupRect

    public var id: String { path }

    /// The split's length along its direction, in an area of this size.
    public func length(width: Double, height: Double) -> Double {
        direction == .right ? rect.width * width : rect.height * height
    }

    /// The smallest size of a side: half of the split when it has less room than both sides want.
    public static func least(of length: Double) -> Double {
        min(leastSize, (length / 2).rounded())
    }
}

/// Which way one group lies from another.
public enum GroupSide: Sendable {
    case left, right, up, down

    /// As the tab menu names it.
    var word: String {
        switch self {
        case .left: "Left"
        case .right: "Right"
        case .up: "Top"
        case .down: "Bottom"
        }
    }
}

extension GroupLayout {
    /// Where each group sits.
    public func rects(in rect: GroupRect = GroupRect()) -> [Int: GroupRect] {
        switch self {
        case .group(let groupId):
            return [groupId: rect]
        case .split(let direction, let ratio, let first, let second):
            let (left, right) = rect.halves(direction, ratio)
            return first.rects(in: left).merging(second.rects(in: right)) { first, _ in first }
        }
    }

    /// The line of every split, the outer ones first.
    public func splitters(in rect: GroupRect = GroupRect(), path: String = "") -> [GroupSplitter] {
        guard case .split(let direction, let ratio, let first, let second) = self else {
            return []
        }
        let (left, right) = rect.halves(direction, ratio)
        return [GroupSplitter(path: path, direction: direction, ratio: ratio, rect: rect)]
            + first.splitters(in: left, path: path + "0") + second.splitters(in: right, path: path + "1")
    }

    /// By the middles of their rooms; nil when one of them is not there.
    func side(from groupId: Int, to otherId: Int) -> GroupSide? {
        let rects = rects()
        guard groupId != otherId, let from = rects[groupId], let to = rects[otherId] else {
            return nil
        }
        let across = to.x + to.width / 2 - (from.x + from.width / 2)
        let along = to.y + to.height / 2 - (from.y + from.height / 2)
        if abs(across) >= abs(along) {
            return across > 0 ? .right : .left
        }
        return along > 0 ? .down : .up
    }
}
