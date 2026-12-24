import NibtreeTokens
import SwiftUI

/// A reorder list's sizes and drawing, as ReorderList.svelte's `.row-wrap`, `.row`, `.grip` and `.end` rules do.
struct NReorderListLook: Sendable {
    static let dropLine = GMReorderListTokens.dropLine
    /// A row's `border-bottom: 1px solid`.
    static let line: CGFloat = 1

    /// The grip: two vertical ellipses pulled together by the smallest space.
    @MainActor
    private static let grip: NTextSpec = {
        let font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.tiny)
        return NTextSpec(
            text: "\u{22EE}\u{22EE}", font: font, kerning: -GMSpace.s1, tabular: false, truncate: false,
            line: NTextMetrics.lineBox(font, lineHeight: nil), tone: .textFaint, strike: false)
    }()

    let count: Int
    let box: NListBoxLook
    let gripSize: CGSize

    @MainActor
    init(count: Int, most: CGFloat?) {
        self.count = count
        box = NListBoxLook(most: most, least: nil)
        gripSize = CGSize(width: Self.grip.layout(width: nil).width, height: Self.grip.line.height)
    }

    /// Where a row's own views start: after its padding, the grip and the gap.
    var contentLeft: CGFloat { GMReorderListTokens.rowPaddingLeft + gripSize.width + GMReorderListTokens.gap }

    /// A row's height around views this tall.
    func rowHeight(content: CGFloat) -> CGFloat {
        max(content, gripSize.height) + 2 * GMReorderListTokens.rowPaddingY
    }

    /// Everything of the rows but their own views: the line under each, the focused one's background, the grips and
    /// the drop line. `inset` is the box's border when the rows' layout has it around them.
    @MainActor
    func draw(
        core: NReorderCore, focused: Int?, drag: NReorderDrag?, inset: CGFloat, size: CGSize, palette: Palette,
        scale: CGFloat, in cg: CGContext
    ) {
        let grip = Self.grip.layout(width: nil)
        // SwiftUI drew the canvas at its place rounded to device pixels; box edges sit on the window's whole pixels.
        let phase = core.origin.y - (core.origin.y * scale).rounded() / scale
        let snap = { (value: CGFloat) in ((value + phase) * scale).rounded() / scale }
        let width = max(0, size.width - 2 * inset)
        let left = inset + core.origin.x - (core.origin.x * scale).rounded() / scale
        for (index, place) in core.places.enumerated() {
            let top = place.top + Self.dropLine
            cg.setFillColor(palette.cgColor(.border))
            cg.fill(CGRect(x: inset, y: snap(place.top + place.height) - Self.line, width: width, height: Self.line))
            let lifted = drag?.from == index
            if lifted {
                // The background and the grip fade as one, like the row's views.
                cg.saveGState()
                cg.setAlpha(Self.liftedOpacity)
                cg.beginTransparencyLayer(auxiliaryInfo: nil)
            }
            if focused == index {
                let (start, end) = (snap(top), snap(top + place.row))
                cg.setFillColor(palette.cgColor(.selected))
                cg.fill(CGRect(x: inset, y: start, width: width, height: end - start))
            }
            let gripTop = top + (place.row - gripSize.height) / 2 + phase
            cg.saveGState()
            cg.translateBy(x: left + GMReorderListTokens.rowPaddingLeft, y: gripTop)
            NTextEngine.draw(
                grip, line: Self.grip.line, color: palette.cgColor(.textFaint), strike: nil, scale: scale, in: cg,
                phase: gripTop)
            cg.restoreGState()
            if lifted {
                cg.endTransparencyLayer()
                cg.restoreGState()
            }
        }
        if let line = drag?.line {
            let top = core.places.indices.contains(line) ? core.places[line].top : core.end
            cg.setFillColor(palette.cgColor(.accent))
            cg.fill(CGRect(x: inset, y: snap(top), width: width, height: Self.dropLine))
        }
    }

    /// `.lifted`: the row being dragged.
    static let liftedOpacity = 0.5
}

/// What a view in a reorder list's layout is: the canvas under the rows, or a part of the item at an index.
enum NReorderPart: LayoutValueKey {
    static let defaultValue = Kind.face

    enum Kind: Sendable {
        case face
        case heading(Int)
        case row(Int)
        case detail(Int)
    }
}

/// The whole list as one layout: for each item its heading, then its box with the row's views in a line after the grip
/// and its detail under them. `overflow` set means the rows are the whole list: the box's border and height are theirs
/// too, and it hears when they do not fit.
struct NReorderListRows: Layout {
    let look: NReorderListLook
    let core: NReorderCore
    let overflow: NOptionListOverflow?

    struct Cache {
        var width: CGFloat??
        /// Each subview's place, from the rows' top left corner.
        var frames: [CGRect] = []
        var places: [NReorderPlace] = []
        var size = CGSize.zero
    }

    private struct Item {
        var heading: [Int] = []
        var row: [Int] = []
        var detail: [Int] = []
    }

    private var inset: CGFloat { overflow == nil ? 0 : NListBoxLook.border }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = Cache()
    }

    private func items(_ subviews: Subviews) -> [Item] {
        var items = [Item](repeating: Item(), count: look.count)
        for index in subviews.indices {
            switch subviews[index][NReorderPart.self] {
            case .heading(let item) where item < items.count: items[item].heading.append(index)
            case .row(let item) where item < items.count: items[item].row.append(index)
            case .detail(let item) where item < items.count: items[item].detail.append(index)
            default: break
            }
        }
        return items
    }

    /// A row's views with their widths: the growing ones share what the others and the gaps leave, as in `NStack`.
    private func line(_ indices: [Int], subviews: Subviews, room: CGFloat?) -> [CGSize] {
        let grows = indices.map { subviews[$0][NStackGrows.self] }
        var sizes = zip(indices, grows).map { index, grows -> CGSize in
            if grows && room != nil {
                return .zero
            }
            let size = subviews[index].sizeThatFits(.unspecified)
            let exact = subviews[index][NExactWidth.self] ?? size.width
            return CGSize(width: min(exact, size.width), height: size.height)
        }
        let growing = grows.filter { $0 }.count
        if let room, growing > 0 {
            let used = sizes.reduce(0) { $0 + $1.width } + CGFloat(indices.count - 1) * GMReorderListTokens.gap
            let share = max(0, room - used) / CGFloat(growing)
            for (place, index) in indices.enumerated() where grows[place] {
                let offer = ProposedViewSize(width: share, height: nil)
                sizes[place] = CGSize(width: share, height: subviews[index].sizeThatFits(offer).height)
            }
        }
        return sizes
    }

    /// A height SwiftUI rounded up to a device pixel, with the fraction of the text area in it: all else in such a
    /// block is a whole number of points high.
    static func exact(_ height: CGFloat, bottom: CGFloat?) -> CGFloat {
        guard let bottom else {
            return height
        }
        let exact = height.rounded(.down) + bottom - bottom.rounded(.down)
        return exact > height ? exact - 1 : exact
    }

    /// Places everything for this width, once.
    private func measure(_ subviews: Subviews, width: CGFloat?, cache: inout Cache) {
        guard cache.width != .some(width) else {
            return
        }
        var frames = [CGRect](repeating: .zero, count: subviews.count)
        var places: [NReorderPlace] = []
        var (y, widest): (CGFloat, CGFloat) = (0, 0)
        /// A heading or a detail: a block as wide as the list.
        func block(_ index: Int) {
            let size = subviews[index].dimensions(in: ProposedViewSize(width: width, height: nil))
            let height = Self.exact(size.height, bottom: size[explicit: .nibtreeExactBottom])
            frames[index] = CGRect(x: 0, y: y, width: width ?? size.width, height: height)
            y += height
            widest = max(widest, size.width)
        }
        for item in items(subviews) {
            item.heading.forEach(block)
            let top = y
            y += NReorderListLook.dropLine
            let room = width.map { max(0, $0 - look.contentLeft - GMReorderListTokens.rowPaddingRight) }
            let sizes = line(item.row, subviews: subviews, room: room)
            let height = look.rowHeight(content: sizes.map(\.height).max() ?? 0)
            var x = look.contentLeft
            for (index, size) in zip(item.row, sizes) {
                frames[index] = CGRect(origin: CGPoint(x: x, y: y + (height - size.height) / 2), size: size)
                x += size.width + GMReorderListTokens.gap
            }
            widest = max(widest, x - GMReorderListTokens.gap + GMReorderListTokens.rowPaddingRight)
            y += height
            item.detail.forEach(block)
            y += NReorderListLook.line
            places.append(NReorderPlace(top: top, height: y - top, row: height))
        }
        let size = CGSize(width: width ?? widest, height: y + NReorderListLook.dropLine)
        cache = Cache(width: .some(width), frames: frames, places: places, size: size)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        measure(subviews, width: offered.map { max(0, $0 - 2 * inset) }, cache: &cache)
        let rows = cache.size
        return CGSize(
            width: offered ?? rows.width + 2 * inset,
            height: overflow == nil ? rows.height : look.box.height(rows: rows.height, offered: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        measure(subviews, width: max(0, bounds.width - 2 * inset), cache: &cache)
        if let overflow, cache.size.height > bounds.height - 2 * inset + 0.5 {
            overflow.report()
        }
        core.origin = bounds.origin
        core.places = cache.places.map { place in
            NReorderPlace(top: place.top + inset, height: place.height, row: place.row)
        }
        core.end = cache.size.height - NReorderListLook.dropLine + inset
        for (index, subview) in subviews.enumerated() {
            if case .face = subview[NReorderPart.self] {
                subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
                continue
            }
            let frame = cache.frames[index]
            subview.place(
                at: CGPoint(x: bounds.minX + inset + frame.minX, y: bounds.minY + inset + frame.minY),
                anchor: .topLeading, proposal: ProposedViewSize(frame.size))
        }
    }
}
