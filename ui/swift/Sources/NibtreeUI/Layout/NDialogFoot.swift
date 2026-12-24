import NibtreeTokens
import SwiftUI

/// The footer: the footnote's views from the start, on one line of text, and the actions at the end. It takes no room
/// when both are empty.
struct NDialogFoot: Layout {
    let look: NDialogLook

    private struct Measured {
        var notes: [(view: LayoutSubview, size: CGSize, baseline: CGFloat)] = []
        var actions: (views: LayoutSubviews, size: CGSize)?
        /// The footnote's line: its height and where its text stands.
        var line: CGFloat = 0
        var baseline: CGFloat = 0

        var height: CGFloat { max(line, actions?.size.height ?? 0) }
    }

    private var row: NStackLayout {
        NStackLayout(axis: .horizontal, spacing: look.footGap, align: .center, justify: .end)
    }

    private func measure(_ subviews: Subviews, width: CGFloat) -> Measured {
        var measured = Measured()
        let actions = subviews[NDialogPart.range(.actions, in: subviews)]
        var sizes = row.makeCache(subviews: actions)
        let size = row.sizeThatFits(proposal: .unspecified, subviews: actions, cache: &sizes)
        if size.width > 0 {
            measured.actions = (actions, size)
        }
        let insets = look.footInsets
        let taken = measured.actions.map { $0.size.width + look.footGap } ?? 0
        let room = ProposedViewSize(width: max(0, width - insets.leading - insets.trailing - taken), height: nil)
        var (above, below) = (look.strut.baseline, look.strut.height - look.strut.baseline)
        for subview in subviews where subview[NDialogPart.self] != .actions {
            let dimensions = subview.dimensions(in: room)
            // A view with no text of its own sits in the middle of the line.
            let baseline =
                dimensions[explicit: VerticalAlignment.firstTextBaseline]
                ?? dimensions.height / 2 + look.strut.baseline - look.strut.height / 2
            let size = CGSize(width: dimensions.width, height: dimensions.height)
            measured.notes.append((subview, size, baseline))
            above = max(above, baseline)
            below = max(below, size.height - baseline)
        }
        if !measured.notes.isEmpty {
            measured.line = above + below
            measured.baseline = above
        }
        return measured
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? look.width.points
        let measured = measure(subviews, width: width)
        guard measured.actions != nil || !measured.notes.isEmpty else {
            return CGSize(width: width, height: 0)
        }
        let insets = look.footInsets
        return CGSize(width: width, height: look.footMargin + insets.top + measured.height + insets.bottom)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let measured = measure(subviews, width: bounds.width)
        let insets = look.footInsets
        let top = bounds.minY + look.footMargin + insets.top
        if let actions = measured.actions {
            let corner = CGPoint(
                x: bounds.maxX - insets.trailing - actions.size.width,
                y: top + (measured.height - actions.size.height) / 2)
            var sizes = row.makeCache(subviews: actions.views)
            row.placeSubviews(
                in: CGRect(origin: corner, size: actions.size), proposal: ProposedViewSize(actions.size),
                subviews: actions.views, cache: &sizes)
        }
        var x = bounds.minX + insets.leading
        let line = top + (measured.height - measured.line) / 2 + measured.baseline
        for note in measured.notes {
            note.view.place(
                at: CGPoint(x: x, y: line - note.baseline), anchor: .topLeading, proposal: ProposedViewSize(note.size))
            x += note.size.width
        }
    }
}
