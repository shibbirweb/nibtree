import NibtreeTokens
import SwiftUI

/// What a view in a dialog's layouts is; each view of a slot carries its slot.
enum NDialogPart: LayoutValueKey {
    /// The dim area over the whole room, and the canvas of the box.
    case backdrop, face
    /// A split or a view dialog's inside, which is cut off at the box's round corners.
    case inside
    /// The title when it is a view, with the room under it, and a head.
    case title, head
    case toolbar, sidebar
    /// The content, which gives way when the dialog has less room than all of it, or its scroll view.
    case body, scroller
    case footnote, actions

    static let defaultValue = NDialogPart.footnote

    /// The views of a slot, which stand next to each other.
    static func range(_ part: NDialogPart, in subviews: LayoutSubviews) -> Range<Int> {
        let all = subviews.indices.filter { subviews[$0][NDialogPart.self] == part }
        return (all.first ?? 0)..<(all.last.map { $0 + 1 } ?? 0)
    }
}

/// Where a dialog's layout put what its canvas draws, from the box's corner.
struct NDialogPlaces {
    /// The title, when the canvas draws it.
    var title: CGRect?
    /// The tops of the lines above a view's body and a panel's footer.
    var lines: [CGFloat] = []
}

/// A dialog's column in its border and padding: every view as wide as it. The body gets what the other views leave of
/// the height on offer (a `fixed` dialog's all of it).
struct NDialogFlow: Sendable {
    let look: NDialogLook
    /// The canvas draws the title.
    let drawsTitle: Bool
    let scrolls: Bool

    struct Measured {
        var places = NDialogPlaces()
        var single: [(view: Int, box: CGRect)] = []
        var body: (views: Range<Int>, box: CGRect) = (0..<0, .zero)
        var foot: (views: Range<Int>, box: CGRect) = (0..<0, .zero)
        var height: CGFloat = 0
        /// The body needs more than its room.
        var overflows = false
    }

    /// How the content stands in the body: a view's in a row.
    var stack: NStackLayout {
        let row = look.variant == .view
        return NStackLayout(
            axis: row ? .horizontal : .vertical, spacing: look.bodyGap, align: .stretch, justify: .start,
            insets: look.bodyInsets, fills: row, block: look.variant == .message)
    }

    /// The title's box at `corner`, as high as its lines.
    static func title(_ look: NDialogLook, at corner: CGPoint, width: CGFloat) -> CGRect {
        let lines = MainActor.assumeIsolated { look.title.layout(width: width).lines.count }
        return CGRect(origin: corner, size: CGSize(width: width, height: CGFloat(lines) * look.title.line.height))
    }

    /// Everything in a box of this width and at most this height. A fixed dialog's body is asked with the room it
    /// gets, so that content which scrolls by itself is not measured at its full length.
    func measure(_ subviews: LayoutSubviews, width: CGFloat, height: CGFloat?) -> Measured {
        let insets = look.insets
        let inner = max(0, width - insets.leading - insets.trailing)
        let offer = ProposedViewSize(width: inner, height: nil)
        var measured = Measured()
        var y = insets.top
        if drawsTitle {
            let title = Self.title(look, at: CGPoint(x: insets.leading, y: y), width: inner)
            measured.places.title = title
            y = title.maxY + GMDialogTokens.titleGap
        }
        for part in [NDialogPart.title, .head, .toolbar] {
            for index in NDialogPart.range(part, in: subviews) {
                let height = subviews[index].sizeThatFits(offer).height
                measured.single.append((index, CGRect(x: insets.leading, y: y, width: inner, height: height)))
                y += height + (part == .title ? GMDialogTokens.titleGap : 0)
            }
        }
        let top = y
        let notes = NDialogPart.range(.footnote, in: subviews)
        let actions = NDialogPart.range(.actions, in: subviews)
        let foot = notes.isEmpty ? actions : actions.isEmpty ? notes : notes.lowerBound..<actions.upperBound
        var none: () = ()
        let footHeight = NDialogFoot(look: look).sizeThatFits(
            proposal: offer, subviews: subviews[foot], cache: &none
        ).height
        let room = height.map { max(0, $0 - top - footHeight - insets.bottom) }
        let bodyOffer = ProposedViewSize(width: inner, height: look.fixed ? room : nil)
        let scroller = scrolls ? NDialogPart.range(.scroller, in: subviews).first : nil
        let views = NDialogPart.range(.body, in: subviews)
        let natural: CGFloat
        if let scroller {
            natural = subviews[scroller].sizeThatFits(bodyOffer).height
        } else {
            var sizes = stack.makeCache(subviews: subviews[views])
            natural = stack.sizeThatFits(proposal: bodyOffer, subviews: subviews[views], cache: &sizes).height
        }
        let given = look.fixed ? room ?? natural : min(natural, room ?? natural)
        let body = CGRect(x: insets.leading, y: top, width: inner, height: given)
        if let scroller {
            measured.single.append((scroller, body))
        } else {
            measured.body = (views, body)
        }
        measured.overflows = room.map { natural > $0 + 0.5 } ?? false
        measured.foot = (foot, CGRect(x: insets.leading, y: body.maxY, width: inner, height: footHeight))
        measured.height = body.maxY + footHeight + insets.bottom
        if look.variant == .view {
            measured.places.lines.append(top)
        }
        if look.variant == .panel, footHeight > 0 {
            measured.places.lines.append(body.maxY)
        }
        return measured
    }

    func place(_ measured: Measured, _ subviews: LayoutSubviews, at corner: CGPoint) {
        for (index, box) in measured.single {
            subviews[index].place(
                at: CGPoint(x: corner.x + box.minX, y: corner.y + box.minY), anchor: .topLeading,
                proposal: ProposedViewSize(box.size))
        }
        let views = subviews[measured.body.views]
        let body = measured.body.box.offsetBy(dx: corner.x, dy: corner.y)
        var sizes = stack.makeCache(subviews: views)
        stack.placeSubviews(in: body, proposal: ProposedViewSize(body.size), subviews: views, cache: &sizes)
        let foot = measured.foot.box.offsetBy(dx: corner.x, dy: corner.y)
        var none: () = ()
        NDialogFoot(look: look).placeSubviews(
            in: foot, proposal: ProposedViewSize(foot.size), subviews: subviews[measured.foot.views], cache: &none)
    }
}

/// The whole room on offer as one layout: the dim area over all of it, the canvas of the box at its place, and in the
/// box the dialog's own views, or the `inside` of one that cuts its content off. `overflow` hears when the body does
/// not fit (nil once it scrolls).
struct NDialogRoom: Layout {
    let flow: NDialogFlow
    let watch: NDialogWatch
    /// How far the dialog was moved.
    let offset: CGSize
    /// Pixels for each point.
    let scale: CGFloat
    /// How far the canvas reaches past the box, for the shadow.
    let reach: CGFloat
    let overflow: NOptionListOverflow?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (look, room) = (flow.look, bounds.size)
        let width = look.width(in: room)
        let most = look.height(in: room)
        let measured = look.fixed ? nil : flow.measure(subviews, width: width, height: most)
        let size = CGSize(width: width, height: measured?.height ?? most ?? 0)
        let box = look.box(size, in: room)
        // On a whole pixel, as a share of the room's height rarely is: WebKit starts the texts in it there too.
        let pixel = { (place: CGFloat) in (place * scale).rounded() / scale }
        let corner = CGPoint(
            x: pixel(bounds.minX + box.minX + offset.width), y: pixel(bounds.minY + box.minY + offset.height))
        let watch = watch
        MainActor.assumeIsolated {
            watch.room = room
            watch.box = box
            watch.placed.origin = corner
            if let measured {
                watch.placed.places = measured.places
            }
        }
        for subview in subviews {
            switch subview[NDialogPart.self] {
            case .backdrop:
                subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(room))
            case .face:
                subview.place(
                    at: CGPoint(x: corner.x - reach, y: corner.y - reach), anchor: .topLeading,
                    proposal: ProposedViewSize(width: size.width + 2 * reach, height: size.height + 2 * reach))
            case .inside:
                subview.place(at: corner, anchor: .topLeading, proposal: ProposedViewSize(size))
            default:
                break
            }
        }
        if let measured {
            if measured.overflows {
                overflow?.report()
            }
            flow.place(measured, subviews, at: corner)
        }
    }
}

/// The inside of a view dialog: its column, in all of the box.
struct NDialogColumn: Layout {
    let flow: NDialogFlow
    let placed: NDialogPlaced
    let overflow: NOptionListOverflow?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let measured = flow.measure(subviews, width: bounds.width, height: bounds.height)
        placed.places = measured.places
        if measured.overflows {
            overflow?.report()
        }
        flow.place(measured, subviews, at: bounds.origin)
    }
}
