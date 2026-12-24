import NibtreeTokens
import SwiftUI

/// A pick list's lines as one drawing: the headings, the items, or the words when nothing matches. Only while they all
/// fit: a list that scrolls has a view per line, to scroll to.
struct NPickListSheet: Sendable {
    enum Line: Sendable {
        case words(NTextSpec, EdgeInsets)
        case item(NListRowLook)
    }

    /// Where the lines were laid out, for the drawing and the pointer.
    final class Placed: @unchecked Sendable {
        var origin = CGPoint.zero
        var width: CGFloat?
        var boxes: [CGRect] = []
        var total: CGFloat = 0
    }

    let lines: [Line]
    let placed = Placed()

    /// The lines under each other in the list's padding, once for a width.
    @MainActor
    func measure(width: CGFloat) {
        guard placed.width != width else {
            return
        }
        placed.width = width
        var y = NPickListLook.paddingY
        placed.boxes = lines.map { line in
            let height: CGFloat
            switch line {
            case .words(let spec, let insets):
                let room = max(0, width - insets.leading - insets.trailing)
                let count = spec.text.isEmpty ? 0 : spec.layout(width: room).lines.count
                height = CGFloat(count) * spec.line.height + insets.top + insets.bottom
            case .item(let look):
                height = look.height
            }
            defer { y += height }
            return CGRect(x: 0, y: y, width: width, height: height)
        }
        placed.total = y + NPickListLook.paddingY
    }

    @MainActor
    var naturalWidth: CGFloat {
        lines.map { line in
            switch line {
            case .words(let spec, let insets):
                return spec.layout(width: nil).width + insets.leading + insets.trailing
            case .item(let look):
                let parts = look.widths(in: nil)
                return parts.label + parts.note + (look.note == nil ? 0 : GMListRowTokens.gap)
                    + 2 * GMListRowTokens.paddingX
            }
        }.max() ?? 0
    }

    /// The line at a height in the list, if there is one.
    func index(at y: CGFloat) -> Int? {
        placed.boxes.firstIndex { y >= $0.minY && y < $0.maxY }
    }

    @MainActor
    func draw(palette: Palette, scale: CGFloat, in cg: CGContext) {
        let pixel = { (value: CGFloat) in (value * scale).rounded() / scale }
        let origin = placed.origin
        for (line, box) in zip(lines, placed.boxes) {
            let spot = CGPoint(x: origin.x + box.minX, y: origin.y + box.minY)
            cg.saveGState()
            switch line {
            case .words(let spec, let insets):
                // At the exact place, which SwiftUI rounded for the canvas.
                cg.translateBy(
                    x: spot.x + insets.leading - pixel(origin.x), y: spot.y + insets.top - pixel(origin.y))
                if !spec.text.isEmpty {
                    let room = max(0, box.width - insets.leading - insets.trailing)
                    NTextEngine.draw(
                        spec.layout(width: room), line: spec.line, color: palette.cgColor(spec.tone), strike: nil,
                        scale: scale, in: cg)
                }
            case .item(let look):
                look.place(at: spot, width: box.width)
                cg.translateBy(x: pixel(spot.x) - pixel(origin.x), y: pixel(spot.y) - pixel(origin.y))
                if look.disabled {
                    cg.setAlpha(NListRowLook.disabledOpacity)
                    cg.beginTransparencyLayer(auxiliaryInfo: nil)
                }
                look.draw(size: box.size, palette: palette, scale: scale, in: cg)
                if look.disabled {
                    cg.endTransparencyLayer()
                }
            }
            cg.restoreGState()
        }
    }
}

/// The lines in one canvas, at most `NPickListLook.most` tall; `overflow` hears when they do not fit. The pointer and a
/// click find their line by its height.
struct NPickListWhole: View {
    let sheet: NPickListSheet
    let overflow: NOptionListOverflow
    let onHover: (Int) -> Void
    let onPick: (Int) -> Void

    var body: some View {
        let sheet = sheet
        NPickListWholeFrame(sheet: sheet, overflow: overflow) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    context.withCGContext { cg in
                        sheet.draw(palette: palette, scale: scale, in: cg)
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            if case .active(let spot) = phase, let index = sheet.index(at: spot.y) {
                onHover(index)
            }
        }
        .onTapGesture(coordinateSpace: .local) { spot in
            if let index = sheet.index(at: spot.y) {
                onPick(index)
            }
        }
    }
}

private struct NPickListWholeFrame: Layout {
    let sheet: NPickListSheet
    let overflow: NOptionListOverflow

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return MainActor.assumeIsolated {
            let width = offered ?? sheet.naturalWidth
            sheet.measure(width: width)
            return CGSize(width: width, height: min(sheet.placed.total, NPickListLook.most))
        }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        MainActor.assumeIsolated { sheet.measure(width: bounds.width) }
        sheet.placed.origin = bounds.origin
        if sheet.placed.total > bounds.height + 0.5 {
            overflow.report()
        }
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}
