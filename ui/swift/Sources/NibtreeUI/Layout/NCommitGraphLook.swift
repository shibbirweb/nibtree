import NibtreeTokens
import SwiftUI

/// A graph row's size, and how it draws its lines and its node, from CommitGraph.svelte's rules.
struct NCommitGraphLook: Sendable {
    /// CommitGraph.svelte's `.halo`: `stroke-width: 1.5` and `opacity: 0.45`.
    static let haloLine: CGFloat = 1.5
    static let haloOpacity: CGFloat = 0.45

    /// The palette's lane colors, the same in every theme.
    static let laneColors: [CGColor] = GMPalette.graphLane.map { value in
        CGColor(srgbRed: value.red / 255, green: value.green / 255, blue: value.blue / 255, alpha: value.alpha)
    }

    let row: NGraphRow
    let size: CGSize
    let head: Bool
    let merge: Bool
    let nodeOnly: Bool

    init(row: NGraphRow, laneCount: Int, rowHeight: NRowHeight, head: Bool, merge: Bool, nodeOnly: Bool) {
        self.row = row
        self.head = head
        self.merge = merge
        self.nodeOnly = nodeOnly
        size = CGSize(width: NGraphModel.width(laneCount: nodeOnly ? 1 : laneCount), height: rowHeight.points)
    }

    /// The node's center. Alone, it stands in the first lane.
    var node: CGPoint {
        CGPoint(x: NGraphModel.laneX(nodeOnly ? 0 : row.lane), y: size.height / 2)
    }

    var lines: [NGraphLine] {
        nodeOnly ? [] : NGraphModel.lines(row, height: size.height)
    }

    /// `background` is the color of the row under the graph, which fills a merge's ring.
    func draw(background: CGColor, in cg: CGContext) {
        cg.setLineWidth(GMCommitGraphTokens.line)
        cg.setLineCap(.round)
        for line in lines {
            cg.setStrokeColor(Self.laneColors[line.color])
            cg.move(to: line.start)
            if line.isStraight {
                cg.addLine(to: line.end)
            } else {
                cg.addCurve(to: line.end, control1: line.control1, control2: line.control2)
            }
            cg.strokePath()
        }
        let color = Self.laneColors[NGraphModel.laneColor(row.color)]
        if head {
            cg.setStrokeColor(color.copy(alpha: color.alpha * Self.haloOpacity) ?? color)
            cg.setLineWidth(Self.haloLine)
            cg.strokeEllipse(in: circle(GMCommitGraphTokens.halo))
        }
        if merge {
            cg.setFillColor(background)
            cg.setStrokeColor(color)
            cg.setLineWidth(GMCommitGraphTokens.line)
            cg.addEllipse(in: circle(GMCommitGraphTokens.ring))
            cg.drawPath(using: .fillStroke)
        } else {
            cg.setFillColor(color)
            cg.fillEllipse(in: circle(head ? GMCommitGraphTokens.nodeHead : GMCommitGraphTokens.node))
        }
    }

    private func circle(_ radius: CGFloat) -> CGRect {
        CGRect(x: node.x - radius, y: node.y - radius, width: radius * 2, height: radius * 2)
    }
}
