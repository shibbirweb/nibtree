import CoreGraphics

/// A selection's soft corners, only on the outside of its shape: ui/web `editor/selection.ts`. A selection is up to
/// three boxes (the first row, the full rows between and the last one), and a corner where two of them meet is square.
enum NSelectionShape {
    struct Corners: OptionSet, Hashable, Sendable {
        let rawValue: Int

        static let topLeft = Corners(rawValue: 1)
        static let topRight = Corners(rawValue: 2)
        static let bottomLeft = Corners(rawValue: 4)
        static let bottomRight = Corners(rawValue: 8)
        static let all: Corners = [.topLeft, .topRight, .bottomLeft, .bottomRight]
    }

    /// The gap allowed between boxes that touch.
    private static let touch: CGFloat = 1.5

    /// The corners of each box that lie on the outside of the shape.
    static func corners(_ boxes: [CGRect]) -> [Corners] {
        boxes.indices.map { index in
            let box = boxes[index]
            let others = boxes.indices.filter { $0 != index }.map { boxes[$0] }
            func isOutside(above: Bool, _ x: CGFloat) -> Bool {
                !others.contains { goesOn(box, $0, above: above, x) }
            }
            var corners: Corners = []
            if isOutside(above: true, box.minX + 1) {
                corners.insert(.topLeft)
            }
            if isOutside(above: true, box.maxX - 1) {
                corners.insert(.topRight)
            }
            if isOutside(above: false, box.minX + 1) {
                corners.insert(.bottomLeft)
            }
            if isOutside(above: false, box.maxX - 1) {
                corners.insert(.bottomRight)
            }
            return corners
        }
    }

    /// Whether `other` sits right above or below the box and covers `x`, just inside of a corner.
    private static func goesOn(_ box: CGRect, _ other: CGRect, above: Bool, _ x: CGFloat) -> Bool {
        let gap = above ? other.maxY - box.minY : box.maxY - other.minY
        return abs(gap) < touch && other.minX <= x && other.maxX >= x
    }

    /// A box with a radius at `corners`, in a context that counts from the top.
    static func path(_ box: CGRect, corners: Corners, radius: CGFloat) -> CGPath {
        let radius = min(radius, box.width / 2, box.height / 2)
        func at(_ corner: Corners) -> CGFloat { corners.contains(corner) ? radius : 0 }
        let (topLeft, topRight) = (CGPoint(x: box.minX, y: box.minY), CGPoint(x: box.maxX, y: box.minY))
        let (bottomLeft, bottomRight) = (CGPoint(x: box.minX, y: box.maxY), CGPoint(x: box.maxX, y: box.maxY))
        let path = CGMutablePath()
        path.move(to: CGPoint(x: box.minX + at(.topLeft), y: box.minY))
        path.addArc(tangent1End: topRight, tangent2End: bottomRight, radius: at(.topRight))
        path.addArc(tangent1End: bottomRight, tangent2End: bottomLeft, radius: at(.bottomRight))
        path.addArc(tangent1End: bottomLeft, tangent2End: topLeft, radius: at(.bottomLeft))
        path.addArc(tangent1End: topLeft, tangent2End: topRight, radius: at(.topLeft))
        path.closeSubpath()
        return path
    }
}
