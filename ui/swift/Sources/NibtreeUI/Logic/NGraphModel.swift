import CoreGraphics
import NibtreeTokens

/// One row of the log's commit graph, as the app works it out (the web's `GraphRowData`).
public struct NGraphRow: Sendable, Equatable {
    /// An edge's kind, its first number in `edges`: from the row's top to its bottom, from the top to the node, or from
    /// the node to the bottom. Any other number draws as `pass`, as on the web.
    public static let pass = 0
    public static let into = 1
    public static let out = 2

    /// The column of the commit's node.
    public let lane: Int
    /// The node's color index; colors cycle through the palette's lane colors.
    public let color: Int
    /// Flat quadruples: kind, from lane, to lane, color index.
    public let edges: [Int]

    public init(lane: Int, color: Int, edges: [Int]) {
        self.lane = lane
        self.color = color
        self.edges = edges
    }
}

/// One line of a graph row, from its upper end to its lower one: straight, or a curve that leaves and arrives upright.
struct NGraphLine: Equatable {
    let start: CGPoint
    let end: CGPoint
    /// An index in the palette's lane colors.
    let color: Int

    var isStraight: Bool { start.x == end.x }
    /// The curve's control points: each is over or under one end, at the other end's height.
    var control1: CGPoint { CGPoint(x: start.x, y: end.y) }
    var control2: CGPoint { CGPoint(x: end.x, y: start.y) }
}

/// Where a graph row's lanes and lines are: the Swift side of ui/web `logic/graphModel.ts`.
enum NGraphModel {
    /// A log with more lanes shows the first ones; the rest are cut off.
    static let maxLanes = 24

    static func laneX(_ lane: Int) -> CGFloat {
        GMCommitGraphTokens.pad + CGFloat(lane) * GMCommitGraphTokens.laneGap
    }

    static func width(laneCount: Int) -> CGFloat {
        let lanes = min(max(1, laneCount), maxLanes)
        return GMCommitGraphTokens.pad * 2 + CGFloat(lanes - 1) * GMCommitGraphTokens.laneGap
    }

    /// The lane color of any color index, negative ones too.
    static func laneColor(_ index: Int) -> Int {
        let count = GMPalette.graphLane.count
        return ((index % count) + count) % count
    }

    /// The row's lines in the order they are drawn. Numbers left over after the last whole quadruple are ignored.
    static func lines(_ row: NGraphRow, height: CGFloat) -> [NGraphLine] {
        let edges = row.edges
        let middle = height / 2
        return stride(from: 0, to: edges.count - 3, by: 4).map { index in
            let from = laneX(edges[index + 1])
            let to = laneX(edges[index + 2])
            let color = laneColor(edges[index + 3])
            switch edges[index] {
            case NGraphRow.into:
                return NGraphLine(start: CGPoint(x: from, y: 0), end: CGPoint(x: to, y: middle), color: color)
            case NGraphRow.out:
                return NGraphLine(start: CGPoint(x: from, y: middle), end: CGPoint(x: to, y: height), color: color)
            default:
                return NGraphLine(start: CGPoint(x: from, y: 0), end: CGPoint(x: from, y: height), color: color)
            }
        }
    }
}
