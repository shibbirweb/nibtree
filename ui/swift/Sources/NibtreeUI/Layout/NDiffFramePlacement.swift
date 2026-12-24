import AppKit
import SwiftUI

/// What each subview of a diff frame is, so an empty slot, or one with several views, is still placed right.
enum NDiffFrameRole: Sendable {
    case face, original, modified, findFace, findOriginal, findModified, overview, connector, handle, menu
    /// The place of a label's tooltip in the look's `tips`.
    case tip(Int)
}

struct NDiffFrameRoleKey: LayoutValueKey {
    static let defaultValue: NDiffFrameRole? = nil
}

/// Places a diff frame's parts: the labels' room, the find bars at their own height under it, and the panes, the
/// connector and the handle in the rest. It takes all the room it is given.
struct NDiffFramePlacement: Layout {
    let plan: NDiffFramePlan
    let placed: NDiffFramePlaced

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = bounds.width
        let bars = plan.findBars(width: width)
        let find = findHeights(subviews, bars)
        placed.origin = bounds.origin
        placed.findsOriginal = find.original != nil
        placed.findsModified = find.modified != nil
        // The row is there only while a bar is, with the line under it.
        let isOpen = find.original != nil || find.modified != nil
        let row = isOpen ? max(find.original ?? 0, find.modified ?? 0) + NDiffFramePlan.line : 0
        let top = plan.labelsHeight + row
        let height = max(0, bounds.height - top)
        let panes = plan.panes(width: width)
        let labels = plan.labels(width: width)
        var barTops = (original: plan.labelsHeight, modified: plan.labelsHeight)

        for subview in subviews {
            guard let role = subview[NDiffFrameRoleKey.self] else {
                continue
            }
            var frame = CGRect(x: 0, y: top, width: width, height: height)
            switch role {
            case .face:
                frame = CGRect(origin: .zero, size: bounds.size)
            case .original:
                set(&frame, to: panes.original)
            case .modified:
                set(&frame, to: panes.modified)
            case .findFace:
                frame = CGRect(x: 0, y: plan.labelsHeight, width: width, height: row)
            case .findOriginal:
                let tall = barHeight(subview, bars.original)
                frame = CGRect(x: bars.original.start, y: barTops.original, width: bars.original.length, height: tall)
                barTops.original += tall
            case .findModified:
                let tall = barHeight(subview, bars.modified)
                frame = CGRect(x: bars.modified.start, y: barTops.modified, width: bars.modified.length, height: tall)
                barTops.modified += tall
            case .overview:
                frame.origin.x = max(0, width - plan.rulerWidth)
                frame.size.width = plan.rulerWidth
            case .connector:
                set(&frame, to: plan.connectorSpan(width: width) ?? NDiffFramePlan.Span())
            case .handle, .menu:
                break
            case .tip(let place):
                set(&frame, to: place == 0 && plan.layout == .split ? labels.original : labels.modified)
                frame.origin.y = 0
                frame.size.height = plan.labelsHeight
            }
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), anchor: .topLeading,
                proposal: ProposedViewSize(frame.size))
        }
    }

    private func set(_ frame: inout CGRect, to span: NDiffFramePlan.Span) {
        frame.origin.x = span.start
        frame.size.width = span.length
    }

    private func barHeight(_ subview: LayoutSubview, _ span: NDiffFramePlan.Span) -> CGFloat {
        subview.sizeThatFits(ProposedViewSize(width: span.length, height: nil)).height
    }

    /// The height of each side's find bar; nil for a side without one.
    private func findHeights(
        _ subviews: Subviews, _ bars: NDiffFramePlan.Sides
    ) -> (original: CGFloat?, modified: CGFloat?) {
        var heights: (original: CGFloat?, modified: CGFloat?) = (nil, nil)
        for subview in subviews {
            switch subview[NDiffFrameRoleKey.self] {
            case .findOriginal: heights.original = (heights.original ?? 0) + barHeight(subview, bars.original)
            case .findModified: heights.modified = (heights.modified ?? 0) + barHeight(subview, bars.modified)
            default: break
            }
        }
        return heights
    }
}

/// Hears right clicks (and Ctrl clicks) over a diff's panes, which may be AppKit editors with a menu of their own.
/// Everything else goes to what is under it.
struct NDiffFrameMenu: NSViewRepresentable {
    let oncontextmenu: (NSEvent) -> Void

    func makeNSView(context: Context) -> NDiffFrameMenuView {
        NDiffFrameMenuView()
    }

    func updateNSView(_ view: NDiffFrameMenuView, context: Context) {
        view.oncontextmenu = oncontextmenu
    }
}

final class NDiffFrameMenuView: NSView {
    var oncontextmenu: ((NSEvent) -> Void)?

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let event = NSApp.currentEvent else {
            return nil
        }
        let controlClick = event.type == .leftMouseDown && event.modifierFlags.contains(.control)
        return event.type == .rightMouseDown || controlClick ? super.hitTest(point) : nil
    }

    override func rightMouseDown(with event: NSEvent) {
        oncontextmenu?(event)
    }

    override func mouseDown(with event: NSEvent) {
        oncontextmenu?(event)
    }
}
