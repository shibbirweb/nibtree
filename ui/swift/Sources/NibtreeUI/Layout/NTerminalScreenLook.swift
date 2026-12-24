import NibtreeTokens
import SwiftUI

/// Everything a terminal's screen draws, worked out once from its props as TerminalScreen.svelte's classes do.
struct NTerminalScreenLook: Sendable {
    let status: NTerminalScreenStatus
    /// Nil without words: the web's empty element has no line.
    let message: NTextSpec?
    /// Only in the failed state.
    let detail: NTextSpec?
    /// Where the layout put the parts, for the canvas.
    let placed = NTerminalScreenPlaced()

    static let icon = NIconSize.large.points
    static let spinner = NSpinner.Size.small.points
    /// The drop tint of TerminalScreen.svelte's `color-mix`, and the bell's first opacity.
    static let dropShare = 0.08
    static let flashShare = 0.12

    @MainActor
    init(status: NTerminalScreenStatus, message: String, detail: String) {
        let font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.small)
        let line = NTextMetrics.lineBox(font, lineHeight: nil)
        let spec = { (text: String, tone: GMColorToken) in
            NTextSpec(
                text: text, font: font, kerning: 0, tabular: false, truncate: false, line: line, tone: tone,
                strike: false)
        }
        self.status = status
        self.message =
            message.isEmpty || status == .ready ? nil : spec(message, status == .failed ? .text : .textDim)
        self.detail = detail.isEmpty || status != .failed ? nil : spec(detail, .textDim)
    }

    /// What VoiceOver reads for the drawn words; a starting screen's are the spinner's label.
    func spoken(detail showsDetail: Bool) -> String {
        guard status == .failed else {
            return ""
        }
        return [message?.text, showsDetail ? detail?.text : nil].compactMap { $0 }.joined(separator: ", ")
    }

    /// Lays the parts out for a screen of `size`, with Retry's height when it has one.
    @MainActor
    func arrange(size: CGSize, retry: CGFloat?) {
        switch status {
        case .ready:
            return
        case .starting:
            let room = NTerminalScreenPlan.startingRoom(width: size.width, spinner: Self.spinner)
            let words = message?.layout(width: room)
            var box = CGSize.zero
            if let words, let message {
                // Wrapped words take all the room, like a shrunk flex item.
                box = CGSize(
                    width: words.lines.count > 1 ? room : words.width,
                    height: CGFloat(words.lines.count) * message.line.height)
            }
            placed.message = words
            placed.row = NTerminalScreenPlan.starting(in: size, spinner: Self.spinner, message: box)
        case .failed:
            let words = message?.layout(width: NTerminalScreenPlan.messageRoom(width: size.width))
            let more = detail?.layout(width: NTerminalScreenPlan.detailRoom(width: size.width))
            let height = { (layout: NTextEngine.Layout?, spec: NTextSpec?) -> CGFloat? in
                guard let layout, let spec else {
                    return nil
                }
                return CGFloat(layout.lines.count) * spec.line.height
            }
            placed.message = words
            placed.detail = more
            placed.column = NTerminalScreenPlan.failed(
                height: size.height, icon: Self.icon, message: height(words, message) ?? 0,
                detail: height(more, detail), retry: retry)
        }
    }

    /// The icon and the words in a canvas over the whole screen; `showsDetail` is off while the detail is a view of its
    /// own that can be selected.
    @MainActor
    func draw(size: CGSize, showsDetail: Bool, palette: Palette, scale: CGFloat, in cg: CGContext) {
        // SwiftUI put the canvas on whole device pixels; the words keep the fractions WebKit draws at.
        let shift = CGPoint(
            x: placed.origin.x - (placed.origin.x * scale).rounded() / scale,
            y: placed.origin.y - (placed.origin.y * scale).rounded() / scale)
        let write = {
            (spec: NTextSpec?, layout: NTextEngine.Layout?, left: CGFloat, top: CGFloat, centeredIn: CGFloat?) in
            guard let spec, let layout else {
                return
            }
            cg.saveGState()
            cg.translateBy(x: left + shift.x, y: top + shift.y)
            NTextEngine.draw(
                layout, line: spec.line, color: palette.cgColor(spec.tone), strike: nil, scale: scale, in: cg,
                centeredIn: centeredIn, phase: top + shift.y)
            cg.restoreGState()
        }
        switch status {
        case .ready:
            return
        case .starting:
            write(message, placed.message, placed.row.message.x, placed.row.message.y, nil)
        case .failed:
            drawIcon(width: size.width, shift: shift, palette: palette, scale: scale, in: cg)
            write(message, placed.message, 0, placed.column.message, size.width)
            if showsDetail, let top = placed.column.detail {
                write(detail, placed.detail, 0, top, size.width)
            }
        }
    }

    private func drawIcon(width: CGFloat, shift: CGPoint, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let tone = palette.cgColor(.danger)
        let points = Self.icon
        let key = NIconImages.Key(
            name: .alert, points: points, lineWidth: NIconStroke.normal.width, scale: scale, color: tone)
        guard let image = NIconImages.image(key, color: tone) else {
            return
        }
        // WebKit puts an SVG on whole device pixels.
        let snap = { (value: CGFloat) in (value * scale).rounded() / scale }
        cg.saveGState()
        cg.translateBy(x: snap((width - points) / 2 + shift.x), y: snap(placed.column.icon + shift.y) + points)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
        cg.restoreGState()
    }

    /// The accent outline and tint while files are dragged over the screen.
    static func drawDrop(size: CGSize, palette: Palette, in cg: CGContext) {
        let accent = palette.cgColor(.accent)
        let border = GMTerminalViewTokens.dropBorder
        let box = CGRect(origin: .zero, size: size)
        cg.setFillColor(accent.copy(alpha: accent.alpha * dropShare) ?? accent)
        cg.fill(box)
        cg.setStrokeColor(accent)
        cg.setLineWidth(border)
        cg.stroke(box.insetBy(dx: border / 2, dy: border / 2))
    }
}

/// The laid-out words and where the layout put each part.
final class NTerminalScreenPlaced: @unchecked Sendable {
    var origin = CGPoint.zero
    var message: NTextEngine.Layout?
    var detail: NTextEngine.Layout?
    var row = NTerminalScreenPlan.Row(spinner: .zero, message: .zero)
    var column = NTerminalScreenPlan.Column()
}

/// What a subview is to the screen's layout.
enum NTerminalScreenPart: LayoutValueKey {
    /// Over the whole screen: the canvases, the caller's overlays, and the views that listen.
    case cover
    case element, spinner, detail, retry

    static let defaultValue = NTerminalScreenPart.cover
}

/// The screen's room: the width on offer, and its preset height or the height on offer. Nothing in it gives it a size,
/// as on the web, where all of it is absolutely placed.
struct NTerminalScreenLayout: Layout {
    let look: NTerminalScreenLook
    let height: CGFloat?
    let hidden: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        if hidden {
            return .zero
        }
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let offered = proposal.height.flatMap { $0.isFinite ? $0 : nil }
        return CGSize(width: width ?? 0, height: height ?? offered ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        if hidden {
            for subview in subviews {
                // The terminal keeps its size: resizing it to nothing would wrap all it holds anew.
                let isElement = subview[NTerminalScreenPart.self] == .element
                subview.place(at: bounds.origin, anchor: .topLeading, proposal: isElement ? .unspecified : .zero)
            }
            return
        }
        let retry = subviews.first { $0[NTerminalScreenPart.self] == .retry }
        let retryHeight = retry?.sizeThatFits(.unspecified).height
        look.placed.origin = bounds.origin
        MainActor.assumeIsolated { look.arrange(size: bounds.size, retry: retryHeight) }
        for subview in subviews {
            place(subview, in: bounds)
        }
    }

    private func place(_ subview: LayoutSubview, in bounds: CGRect) {
        let placed = look.placed
        switch subview[NTerminalScreenPart.self] {
        case .cover:
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        case .element:
            let box = NTerminalScreenPlan.element(in: bounds.size)
            subview.place(
                at: CGPoint(x: bounds.minX + box.minX, y: bounds.minY + box.minY), anchor: .topLeading,
                proposal: ProposedViewSize(box.size))
        case .spinner:
            let spot = placed.row.spinner
            subview.place(
                at: CGPoint(x: bounds.minX + spot.x, y: bounds.minY + spot.y), anchor: .topLeading,
                proposal: .unspecified)
        case .detail:
            // One line keeps its own width: SwiftUI's rounded one could be a hair wider than the room.
            let wraps = (placed.detail?.lines.count ?? 0) > 1
            let room = NTerminalScreenPlan.detailRoom(width: bounds.width)
            subview.place(
                at: CGPoint(x: bounds.midX, y: bounds.minY + (placed.column.detail ?? 0)), anchor: .top,
                proposal: ProposedViewSize(width: wraps ? room : nil, height: nil))
        case .retry:
            subview.place(
                at: CGPoint(x: bounds.midX, y: bounds.minY + (placed.column.retry ?? 0)), anchor: .top,
                proposal: .unspecified)
        }
    }
}
