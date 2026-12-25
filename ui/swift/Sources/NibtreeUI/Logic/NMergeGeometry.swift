import CoreGraphics

/// What a chunk of a merge or a diff is, which gives it its color.
public enum NChunkKind: String, CaseIterable, Sendable {
    case modified, added, deleted, conflict
}

/// A chunk's lines on both sides of an `NMergeConnector`, in points from the column's top: `aTop` to `aBottom` on its
/// left edge, `bTop` to `bBottom` on its right one. No height on a side is a gap between two lines. `append` says the
/// change is added after the other side's (both sides added lines), so its button's tooltip says Append.
public struct NConnectorRibbon: Equatable, Sendable {
    public let index: Int
    public let kind: NChunkKind
    public let aTop, aBottom, bTop, bBottom: CGFloat
    public let append: Bool

    public init(
        index: Int, kind: NChunkKind, aTop: CGFloat, aBottom: CGFloat, bTop: CGFloat, bBottom: CGFloat,
        append: Bool = false
    ) {
        self.index = index
        self.kind = kind
        self.aTop = aTop
        self.aBottom = aBottom
        self.bTop = bTop
        self.bBottom = bBottom
        self.append = append
    }

    var top: CGFloat { min(aTop, bTop) }
    var bottom: CGFloat { max(aBottom, bBottom) }
}

/// The part of ui/web's `logic/mergeGeometry.ts` that the connector draws from.
enum NMergeGeometry {
    /// A ribbon from the left edge to the right edge of a `width` wide column (the web's `ribbonPath`).
    static func ribbonPath(_ ribbon: NConnectorRibbon, width: CGFloat) -> CGPath {
        let mid = width / 2
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: ribbon.aTop))
        path.addCurve(
            to: CGPoint(x: width, y: ribbon.bTop), control1: CGPoint(x: mid, y: ribbon.aTop),
            control2: CGPoint(x: mid, y: ribbon.bTop))
        path.addLine(to: CGPoint(x: width, y: ribbon.bBottom))
        path.addCurve(
            to: CGPoint(x: 0, y: ribbon.aBottom), control1: CGPoint(x: mid, y: ribbon.bBottom),
            control2: CGPoint(x: mid, y: ribbon.aBottom))
        path.closeSubpath()
        return path
    }
}
