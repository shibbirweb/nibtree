import CoreGraphics
import NibtreeTokens

/// A part of a grid's area, in fractions of its width and height (ui/web logic/splitGrid.ts `GridRect`).
public struct NGridRect: Equatable, Sendable {
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    /// The part of an area this big, in points.
    func scaled(to size: CGSize) -> CGRect {
        CGRect(
            x: CGFloat(x) * size.width, y: CGFloat(y) * size.height, width: CGFloat(width) * size.width,
            height: CGFloat(height) * size.height)
    }
}

/// Where the second half of a split goes: beside the first, or under it.
public enum NGridDirection: String, CaseIterable, Sendable {
    case right, down
}

/// A split of `rect` at `ratio` of it: the line between its halves.
public struct NGridSplitter: Identifiable, Equatable, Sendable {
    public let id: String
    public let direction: NGridDirection
    public let rect: NGridRect
    public let ratio: Double

    public init(id: String, direction: NGridDirection, rect: NGridRect, ratio: Double) {
        self.id = id
        self.direction = direction
        self.rect = rect
        self.ratio = ratio
    }
}

/// The edges of a group that touch another group, not the area's edge.
struct NGridEdges: Equatable, Sendable {
    let left, top, right, bottom: Bool

    private static let epsilon = 0.0001

    init(of rect: NGridRect) {
        left = rect.x > Self.epsilon
        top = rect.y > Self.epsilon
        right = rect.x + rect.width < 1 - Self.epsilon
        bottom = rect.y + rect.height < 1 - Self.epsilon
    }
}

/// Where a split grid's groups, the lines between them and its splitters go in points: ui/web logic/splitGrid.ts.
/// The layout, the canvas and the clicks all read it, so they always agree.
struct NSplitGridPlan: Equatable, Sendable {
    let groups: [NGridRect]
    let splitters: [NGridSplitter]
    /// The room a group keeps on each edge that touches another group: half a panel gap, or none.
    let gapHalf: CGFloat

    /// A group's box, kept half a gap away from its neighbors.
    func box(of index: Int, in size: CGSize) -> CGRect {
        let edges = NGridEdges(of: groups[index])
        let full = groups[index].scaled(to: size)
        let left = edges.left ? gapHalf : 0
        let top = edges.top ? gapHalf : 0
        let right = edges.right ? gapHalf : 0
        let bottom = edges.bottom ? gapHalf : 0
        return CGRect(
            x: full.minX + left, y: full.minY + top, width: max(0, full.width - left - right),
            height: max(0, full.height - top - bottom))
    }

    /// Where a splitter's line runs, across its split at the ratio: a box with no width, or no height for a split down.
    func line(of splitter: NGridSplitter, in size: CGSize) -> CGRect {
        let full = splitter.rect.scaled(to: size)
        let ratio = CGFloat(splitter.ratio)
        switch splitter.direction {
        case .right:
            return CGRect(x: full.minX + full.width * ratio, y: full.minY, width: 0, height: full.height)
        case .down:
            return CGRect(x: full.minX, y: full.minY + full.height * ratio, width: full.width, height: 0)
        }
    }

    /// The group under a spot, if any. `handles`: the splitters have a handle, which takes the presses on its area.
    func group(at spot: CGPoint, in size: CGSize, handles: Bool) -> Int? {
        if handles, splitters.contains(where: { handleArea(of: $0, in: size).contains(spot) }) {
            return nil
        }
        return groups.indices.last { box(of: $0, in: size).contains(spot) }
    }

    private func handleArea(of splitter: NGridSplitter, in size: CGSize) -> CGRect {
        let half = GMResizeHandleTokens.hitArea / 2
        let across = splitter.direction == .right
        return line(of: splitter, in: size).insetBy(dx: across ? -half : 0, dy: across ? 0 : -half)
    }
}
