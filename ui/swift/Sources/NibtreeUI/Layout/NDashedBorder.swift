import SwiftUI

/// WebKit's dashed rounded border: the box's outline (a Core Graphics rounded rect, which starts halfway down the right
/// side) stroked 2.2 border widths wide with dashes three widths long from phase three, clipped to the border's ring. A
/// gap grows a little when the dashes would not fit the outline evenly.
enum NDashedBorder {
    static func draw(_ box: CGRect, radius: CGFloat, width: CGFloat, color: CGColor, in cg: CGContext) {
        let radius = max(0, min(radius, box.height / 2, box.width / 2))
        let outline = CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil)
        let inner = max(0, radius - width)
        let ring = CGMutablePath()
        ring.addPath(outline)
        ring.addPath(
            CGPath(
                roundedRect: box.insetBy(dx: width, dy: width), cornerWidth: inner, cornerHeight: inner,
                transform: nil))
        let dash = 3 * width
        let count = (2 * (box.width + box.height) - 8 * radius + 2 * .pi * radius) / dash
        var gap = dash
        if count >= 4, Int(count) % 2 != 0, count != count.rounded(.down) {
            gap += dash / (count / 2)
        }
        cg.saveGState()
        cg.addPath(ring)
        cg.clip(using: .evenOdd)
        cg.addPath(outline)
        cg.setStrokeColor(color)
        cg.setLineWidth(width * 2 * 1.1)
        cg.setLineDash(phase: dash, lengths: [dash, gap])
        cg.strokePath()
        cg.restoreGState()
    }
}
