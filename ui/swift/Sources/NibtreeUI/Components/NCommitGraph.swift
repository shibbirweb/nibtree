import NibtreeTokens
import SwiftUI

/// One row of the log's commit graph: lane lines in the palette's lane colors and the commit's node (a ring for a
/// merge, a halo around HEAD). The Swift side of ui/web `CommitGraph` (docs/components/CommitGraph.md). The app
/// computes the lanes; this draws them, usually as `NDataTable`'s `lead` with `leadWidth: NCommitGraph.width(...)`.
/// A ring is filled with the row's own background, which `NDataTable` tells it (`nibtreeRowBackground`). A canvas is
/// not read by VoiceOver, like the web's `aria-hidden` picture.
public struct NCommitGraph: View {
    private let look: NCommitGraphLook

    public init(
        row: NGraphRow, laneCount: Int, rowHeight: NRowHeight = .relaxed, head: Bool = false, merge: Bool = false,
        nodeOnly: Bool = false
    ) {
        look = NCommitGraphLook(
            row: row, laneCount: laneCount, rowHeight: rowHeight, head: head, merge: merge, nodeOnly: nodeOnly)
    }

    /// The width of a graph of `laneCount` lanes, at most 24 (the web's `graphWidth`). `nodeOnly` rows have one.
    public nonisolated static func width(laneCount: Int) -> CGFloat {
        NGraphModel.width(laneCount: laneCount)
    }

    public var body: some View {
        let look = look
        Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let background = palette.cgColor(context.environment.nibtreeRowBackground)
                context.withCGContext { cg in
                    look.draw(background: background, in: cg)
                }
            }
        }
        .frame(width: look.size.width, height: look.size.height)
    }
}
