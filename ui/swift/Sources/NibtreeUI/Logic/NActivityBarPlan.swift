import CoreGraphics
import NibtreeTokens

/// One of the four places of the activity bars' icons: each bar's top and bottom group (`ActivitySlot` in ui/web
/// logic/activityLayout.ts).
public enum NActivitySlot: String, CaseIterable, Sendable {
    case leftTop = "left-top"
    case leftBottom = "left-bottom"
    case rightTop = "right-top"
    case rightBottom = "right-bottom"

    var side: NActivityBarSide { self == .leftTop || self == .leftBottom ? .left : .right }
    var isTop: Bool { self == .leftTop || self == .rightTop }

    init(side: NActivityBarSide, isTop: Bool) {
        self =
            switch side {
            case .left: isTop ? .leftTop : .leftBottom
            case .right: isTop ? .rightTop : .rightBottom
            }
    }
}

/// Where a dragged icon would land: a slot and the position among its icons.
public struct NActivityTarget: Equatable, Sendable {
    public let slot: NActivitySlot
    public let index: Int

    public init(slot: NActivitySlot, index: Int) {
        self.slot = slot
        self.index = index
    }
}

/// Where everything of an activity bar goes, from its top: ActivityBar.svelte's column with its two groups. The
/// drawing, the pointer and a drag all work it out from the same values, so they always agree.
struct NActivityBarPlan: Equatable, Sendable {
    /// Each entry's box.
    private(set) var tops: [CGFloat] = []
    private(set) var heights: [CGFloat] = []
    /// The top of the line that shows where a dragged icon lands.
    private(set) var line: CGFloat?
    /// Where the bottom group's area begins; all of the bar above it is the top group's.
    private(set) var bottomGroupTop: CGFloat
    private let isItem: [Bool]
    private let firstSpacer: Int

    /// `target` is a drag's place in this bar, if it is over it. `height` is the room on offer.
    init(_ entries: [NActivityEntry], target: NActivityTarget? = nil, height: CGFloat) {
        typealias T = GMActivityBarTokens
        isItem = entries.map { if case .item = $0 { true } else { false } }
        firstSpacer = entries.firstIndex { if case .spacer = $0 { true } else { false } } ?? entries.count
        bottomGroupTop = height
        let lineIndex = target.map { Self.lineIndex(of: $0, isItem: isItem, firstSpacer: firstSpacer) }
        let lineRoom = lineIndex == nil ? 0 : T.indicator + T.gap
        let spacers = entries.filter { if case .spacer = $0 { true } else { false } }.count
        let free = max(0, height - Self.natural(entries) - lineRoom)
        let share = spacers > 0 ? free / CGFloat(spacers) : 0
        var y = T.padding
        for (index, entry) in entries.enumerated() {
            if index == lineIndex {
                line = y
                y += lineRoom
            }
            let own = if case .spacer = entry { share } else { Self.height(of: entry) }
            tops.append(y)
            heights.append(own)
            y += own + T.gap
        }
        if lineIndex == entries.count {
            line = y
        }
        if firstSpacer < entries.count {
            // An empty group still has room to drop on.
            let begin = tops[firstSpacer] + heights[firstSpacer] + T.gap
            bottomGroupTop = min(begin, height - T.item)
        } else {
            bottomGroupTop = height - T.item
        }
    }

    static func height(of entry: NActivityEntry) -> CGFloat {
        switch entry {
        case .item: GMActivityBarTokens.item
        case .spacer: 0
        case .divider: 1 + 2 * GMActivityBarTokens.separatorSpace
        }
    }

    /// The height of all entries, with no room between the groups.
    static func natural(_ entries: [NActivityEntry]) -> CGFloat {
        entries.reduce(0) { $0 + height(of: $1) } + CGFloat(max(0, entries.count - 1)) * GMActivityBarTokens.gap
            + 2 * GMActivityBarTokens.padding
    }

    /// The entry the line stands before: dividers do not count as places. Past the last icon it is the group's end.
    private static func lineIndex(of target: NActivityTarget, isItem: [Bool], firstSpacer: Int) -> Int {
        let group = target.slot.isTop ? 0..<firstSpacer : min(firstSpacer + 1, isItem.count)..<isItem.count
        let icons = group.filter { isItem[$0] }
        return icons.indices.contains(target.index) ? icons[target.index] : group.upperBound
    }

    /// The entry whose box holds `y`.
    func index(at y: CGFloat) -> Int? {
        tops.indices.first { y >= tops[$0] && y < tops[$0] + heights[$0] }
    }

    /// Where an icon dropped at `y` lands in the bar at `side`.
    func target(at y: CGFloat, side: NActivityBarSide) -> NActivityTarget {
        let isTop = y < bottomGroupTop
        let middles = tops.indices
            .filter { isItem[$0] && ($0 < firstSpacer) == isTop }
            .map { tops[$0] + heights[$0] / 2 }
        return NActivityTarget(
            slot: NActivitySlot(side: side, isTop: isTop), index: Self.dropIndex(y, middles: middles))
    }

    /// How many icons lie above a pointer at `y`, by their middles (`dropIndex`).
    static func dropIndex(_ y: CGFloat, middles: [CGFloat]) -> Int {
        middles.filter { $0 < y }.count
    }
}
