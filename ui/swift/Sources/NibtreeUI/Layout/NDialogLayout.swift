import NibtreeTokens
import SwiftUI

/// What a view in a dialog's layouts is.
enum NDialogPart: LayoutValueKey {
    /// A view of the column at its own height: the title or head, the toolbar, the footer.
    case row
    /// The content, which gives way when the dialog has less room than all of it.
    case body
    /// The footer's buttons.
    case actions

    static let defaultValue = NDialogPart.row
}

/// The whole room on offer: the dim area (the first view) over all of it, and the dialog's box at its place.
struct NDialogRoom: Layout {
    let look: NDialogLook
    let watch: NDialogWatch

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else {
            return
        }
        let room = bounds.size
        subviews[0].place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(room))
        let width = look.width(in: room)
        let most = look.height(in: room)
        let height: CGFloat =
            if look.fixed, let most {
                most
            } else {
                subviews[1].sizeThatFits(ProposedViewSize(width: width, height: most)).height
            }
        let size = CGSize(width: width, height: height)
        let box = look.box(size, in: room)
        subviews[1].place(
            at: CGPoint(x: bounds.minX + box.minX, y: bounds.minY + box.minY), anchor: .topLeading,
            proposal: ProposedViewSize(size))
        let watch = watch
        MainActor.assumeIsolated {
            watch.room = room
            watch.box = box
        }
    }
}

/// A dialog's column in its border and padding: every view as wide as it. The height on offer is the most it takes (a
/// `fixed` one takes all of it); the body gets what the other views leave, and `overflow` hears when that is too
/// little (nil once the body scrolls).
struct NDialogColumn: Layout {
    let look: NDialogLook
    let overflow: NOptionListOverflow?

    /// Every view's height, the body's as tall as it wants. A fixed dialog's body is asked with the room it gets, so
    /// that content which scrolls by itself is not measured at its full length.
    private func heights(
        _ subviews: Subviews, width: CGFloat, height: CGFloat?
    ) -> (all: [CGFloat], room: CGFloat?) {
        let inner = max(0, width - look.insets.leading - look.insets.trailing)
        let offer = ProposedViewSize(width: inner, height: nil)
        var all = subviews.map { $0[NDialogPart.self] == .body ? 0 : $0.sizeThatFits(offer).height }
        let others = all.reduce(0, +) + look.insets.top + look.insets.bottom
        let room = height.map { max(0, $0 - others) }
        let bodyOffer = ProposedViewSize(width: inner, height: look.fixed ? room : nil)
        for index in subviews.indices where subviews[index][NDialogPart.self] == .body {
            all[index] = subviews[index].sizeThatFits(bodyOffer).height
        }
        return (all, room)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? look.width.points
        let most = proposal.height.flatMap { $0.isFinite ? $0 : nil }
        if look.fixed, let most {
            return CGSize(width: width, height: most)
        }
        let natural =
            heights(subviews, width: width, height: most).all.reduce(0, +) + look.insets.top + look.insets.bottom
        return CGSize(width: width, height: min(natural, most ?? natural))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let measured = heights(subviews, width: bounds.width, height: bounds.height)
        let room = measured.room ?? 0
        let inner = max(0, bounds.width - look.insets.leading - look.insets.trailing)
        var y = bounds.minY + look.insets.top
        for (subview, natural) in zip(subviews, measured.all) {
            var height = natural
            if subview[NDialogPart.self] == .body {
                height = look.fixed ? room : min(natural, room)
                if natural > room + 0.5 {
                    overflow?.report()
                }
            }
            subview.place(
                at: CGPoint(x: bounds.minX + look.insets.leading, y: y), anchor: .topLeading,
                proposal: ProposedViewSize(width: inner, height: height))
            y += height
        }
    }
}

/// The footer: the footnote's views from the start, on one line of text, and the actions at the end. It takes no room
/// when both are empty.
struct NDialogFoot: Layout {
    let look: NDialogLook

    private struct Measured {
        var notes: [(view: LayoutSubview, size: CGSize, baseline: CGFloat)] = []
        var actions: (view: LayoutSubview, size: CGSize)?
        /// The footnote's line: its height and where its text stands.
        var line: CGFloat = 0
        var baseline: CGFloat = 0

        var height: CGFloat { max(line, actions?.size.height ?? 0) }
    }

    private func measure(_ subviews: Subviews, width: CGFloat) -> Measured {
        var measured = Measured()
        for subview in subviews where subview[NDialogPart.self] == .actions {
            let size = subview.sizeThatFits(.unspecified)
            if size.width > 0 {
                measured.actions = (subview, size)
            }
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
            actions.view.place(at: corner, anchor: .topLeading, proposal: ProposedViewSize(actions.size))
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
