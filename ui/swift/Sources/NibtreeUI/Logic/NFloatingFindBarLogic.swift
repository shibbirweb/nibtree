import CoreGraphics

/// The floating find bar's tooltips, with their keys (from the command runtime, never typed by hand); nil keeps the
/// plain name.
public struct NFloatingFindBarTitles: Equatable, Sendable {
    public var previous: String?
    public var next: String?
    public var close: String?

    public init(previous: String? = nil, next: String? = nil, close: String? = nil) {
        self.previous = previous
        self.next = next
        self.close = close
    }
}

/// A floating find bar's buttons, in their order.
enum NFloatingFindBarButton: CaseIterable, Hashable, Sendable {
    case previous, next, close
}

/// How FloatingFindBar.svelte's flex row shares its width between the field and the counter, the two parts that can
/// shrink.
enum NFloatingFindBarLogic {
    /// One shrinking part, as CSS sees it.
    struct Item: Equatable, Sendable {
        /// Its width when there is room.
        let base: CGFloat
        /// Its padding and border, which do not shrink and do not count for its share of the shortage.
        let edges: CGFloat
        /// Its least width.
        let least: CGFloat
    }

    struct Widths: Equatable, Sendable {
        let first: CGFloat
        let second: CGFloat
    }

    /// The two widths in `room`: their own when they fit, else less, each in proportion to its content's width and
    /// never under its least (CSS flexbox, "resolving flexible lengths").
    static func widths(_ first: Item, _ second: Item, in room: CGFloat) -> Widths {
        let own = Widths(first: max(first.base, first.least), second: max(second.base, second.least))
        guard own.first + own.second > room else {
            return own
        }
        // A part already under its least does not take part in the shrinking.
        let firstStays = first.base < first.least
        let secondStays = second.base < second.least
        if firstStays, secondStays {
            return own
        }
        if secondStays {
            return Widths(first: max(first.least, room - second.least), second: second.least)
        }
        if firstStays {
            return Widths(first: first.least, second: max(second.least, room - first.least))
        }
        let contents = (first: first.base - first.edges, second: second.base - second.edges)
        let total = contents.first + contents.second
        let shortage = first.base + second.base - room
        let share = total > 0 ? shortage / total : 0
        let shrunk = Widths(
            first: first.base - contents.first * share, second: second.base - contents.second * share)
        // What one part cannot give, the other gives.
        switch (shrunk.first < first.least, shrunk.second < second.least) {
        case (true, true): return Widths(first: first.least, second: second.least)
        case (true, false): return Widths(first: first.least, second: max(second.least, room - first.least))
        case (false, true): return Widths(first: max(first.least, room - second.least), second: second.least)
        case (false, false): return shrunk
        }
    }
}
