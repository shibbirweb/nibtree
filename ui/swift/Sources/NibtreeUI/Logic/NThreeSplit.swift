/// The widths of three side-by-side panes (a 3-way merge or diff) as two edges, 0 to 1 of the width the panes share:
/// the left pane ends at `leftEnd` and the right pane starts at `rightStart`. Every pane keeps a least share, so none
/// disappears. The same numbers as ui/web logic/threeSplit.ts.
public struct NThreeSplit: Equatable, Sendable {
    public enum Edge: Sendable {
        case leftEnd, rightStart
    }

    public static let minShare = 0.15
    public static let even = NThreeSplit(leftEnd: 1.0 / 3, rightStart: 2.0 / 3)

    public let leftEnd: Double
    public let rightStart: Double

    public init(leftEnd: Double, rightStart: Double) {
        self.leftEnd = leftEnd
        self.rightStart = rightStart
    }

    subscript(edge: Edge) -> Double {
        switch edge {
        case .leftEnd: leftEnd
        case .rightStart: rightStart
        }
    }

    /// The split after moving one edge to `ratio`; the other edge stays put.
    public func moved(_ edge: Edge, to ratio: Double) -> NThreeSplit {
        guard ratio.isFinite else {
            return self
        }
        let least = Self.minShare
        switch edge {
        case .leftEnd:
            return NThreeSplit(leftEnd: min(rightStart - least, max(least, ratio)), rightStart: rightStart)
        case .rightStart:
            return NThreeSplit(leftEnd: leftEnd, rightStart: min(1 - least, max(leftEnd + least, ratio)))
        }
    }

    /// A saved split, or the even one when it is not two numbers that leave every pane its least share.
    public static func read(_ saved: [Double]?) -> NThreeSplit {
        guard let saved, saved.count == 2, saved.allSatisfy(\.isFinite) else {
            return even
        }
        // A small rounding error in a saved value is fine; the check leaves room for it.
        let least = minShare - 1e-9
        let fits = saved[0] >= least && saved[1] - saved[0] >= least && 1 - saved[1] >= least
        return fits ? NThreeSplit(leftEnd: saved[0], rightStart: saved[1]) : even
    }
}
