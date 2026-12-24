/// A changed range: the units of the old text and the ones of the new text that took their place.
struct NDiffChange: Equatable, Sendable {
    var fromA, toA, fromB, toB: Int

    init(_ fromA: Int, _ toA: Int, _ fromB: Int, _ toB: Int) {
        self.fromA = fromA
        self.toA = toA
        self.fromB = fromB
        self.toB = toB
    }

    var lengthA: Int { toA - fromA }
    var lengthB: Int { toB - fromB }

    func moved(_ stepA: Int, _ stepB: Int) -> NDiffChange {
        NDiffChange(fromA + stepA, toA + stepA, fromB + stepB, toB + stepB)
    }
}

/// The difference between two texts, in UTF-16 units: a port of `presentableDiff` in `@codemirror/merge`, so both
/// apps mark the same words. It keeps CodeMirror's rules one by one, also the odd ones.
struct NTextDiff {
    /// CodeMirror's `scanLimit: 500`, which it halves. A deeper search gets a quick, rough answer.
    private static let scanLimit = 250

    private let a: [UInt16]
    private let b: [UInt16]
    private let ahead = Frontier()
    private let back = Frontier()

    private init(_ a: [UInt16], _ b: [UInt16]) {
        self.a = a
        self.b = b
    }

    static func changes(from a: [UInt16], to b: [UInt16]) -> [NDiffChange] {
        if a == b {
            return []
        }
        let found = NTextDiff(a, b).find(0..<a.count, 0..<b.count)
        return NDiffTidy.presentable(NDiffTidy.normalized(found, a, b), a, b)
    }

    private func find(_ wholeA: Range<Int>, _ wholeB: Range<Int>) -> [NDiffChange] {
        let prefix = NDiffMatch.prefix(a, wholeA, b, wholeB)
        let (startA, startB) = (wholeA.lowerBound + prefix, wholeB.lowerBound + prefix)
        let suffix = NDiffMatch.suffix(a, startA..<wholeA.upperBound, b, startB..<wholeB.upperBound)
        let restA = startA..<(wholeA.upperBound - suffix)
        let restB = startB..<(wholeB.upperBound - suffix)
        let all = [NDiffChange(restA.lowerBound, restA.upperBound, restB.lowerBound, restB.upperBound)]
        if restA.isEmpty || restB.isEmpty {
            return all
        }
        // One text inside the other: two insertions or two deletions.
        if restA.count > restB.count, let found = NDiffMatch.index(of: b[restB], in: a[restA]) {
            let start = restA.lowerBound + found
            return [
                NDiffChange(restA.lowerBound, start, restB.lowerBound, restB.lowerBound),
                NDiffChange(start + restB.count, restA.upperBound, restB.upperBound, restB.upperBound),
            ]
        }
        if restB.count > restA.count, let found = NDiffMatch.index(of: a[restA], in: b[restB]) {
            let start = restB.lowerBound + found
            return [
                NDiffChange(restA.lowerBound, restA.lowerBound, restB.lowerBound, start),
                NDiffChange(restA.upperBound, restA.upperBound, start + restA.count, restB.upperBound),
            ]
        }
        if restA.count == 1 || restB.count == 1 {
            return all
        }
        if let shared = NDiffMatch.half(a, restA, b, restB) {
            return around(shared, restA, restB)
        }
        return snake(restA, restB) ?? all
    }

    /// The changes before and after a part both texts have.
    private func around(_ shared: NDiffMatch.Shared, _ partA: Range<Int>, _ partB: Range<Int>) -> [NDiffChange] {
        find(partA.lowerBound..<shared.startA, partB.lowerBound..<shared.startB)
            + find(
                (shared.startA + shared.length)..<partA.upperBound, (shared.startB + shared.length)..<partB.upperBound)
    }

    private func rough(_ partA: Range<Int>, _ partB: Range<Int>) -> [NDiffChange]? {
        NDiffMatch.rough(a, partA, b, partB).map { around($0, partA, partB) }
    }

    /// Myers' O(ND) search from both ends at once. Nil when the parts have nothing in common.
    private func snake(_ partA: Range<Int>, _ partB: Range<Int>) -> [NDiffChange]? {
        let (lengthA, lengthB) = (partA.count, partB.count)
        let shorter = min(lengthA, lengthB)
        if shorter > Self.scanLimit * 16 {
            return shorter > Self.scanLimit * 64 ? nil : rough(partA, partB)
        }
        let middle = (lengthA + lengthB + 1) / 2
        ahead.reset(middle)
        back.reset(middle)
        let isOdd = (lengthA - lengthB) % 2 != 0
        for depth in 0..<middle {
            if depth > Self.scanLimit {
                return rough(partA, partB)
            }
            let met = ahead.advance(
                depth, lengthA, lengthB, middle, against: isOdd ? back : nil, isBack: false
            ) { a[partA.lowerBound + $0] == b[partB.lowerBound + $1] }
                ?? back.advance(
                    depth, lengthA, lengthB, middle, against: isOdd ? nil : ahead, isBack: true
                ) { a[partA.upperBound - $0 - 1] == b[partB.upperBound - $1 - 1] }
            if let met {
                return split(partA, partB, atA: partA.lowerBound + met.x, atB: partB.lowerBound + met.y)
            }
        }
        return nil
    }

    /// Both halves on their own, cut between whole characters.
    private func split(_ partA: Range<Int>, _ partB: Range<Int>, atA: Int, atB: Int) -> [NDiffChange]? {
        var (cutA, cutB) = (atA, atB)
        var isAtEnd = false
        if !NDiffMatch.isWhole(a, cutA) {
            cutA += 1
            isAtEnd = cutA == partA.upperBound
        }
        if !NDiffMatch.isWhole(b, cutB) {
            cutB += 1
            isAtEnd = isAtEnd || cutB == partB.upperBound
        }
        if isAtEnd {
            return nil
        }
        return find(partA.lowerBound..<cutA, partB.lowerBound..<cutB)
            + find(cutA..<partA.upperBound, cutB..<partB.upperBound)
    }
}

/// How far each diagonal of a search has come.
private final class Frontier {
    private var reach: [Int] = []
    private var length = 0
    private var start = 0
    private var end = 0

    func reset(_ middle: Int) {
        length = middle * 2
        reach = Array(repeating: -1, count: length + 2)
        reach[middle + 1] = 0
        start = 0
        end = 0
    }

    /// One step further on every diagonal. Where it meets the search from the other end, both texts are cut there.
    func advance(
        _ depth: Int, _ lengthX: Int, _ lengthY: Int, _ middle: Int, against other: Frontier?, isBack: Bool,
        isSame: (Int, Int) -> Bool
    ) -> (x: Int, y: Int)? {
        var diagonal = start - depth
        while diagonal <= depth - end {
            let spot = middle + diagonal
            let isDown = diagonal == -depth || (diagonal != depth && reach[spot - 1] < reach[spot + 1])
            var x = isDown ? reach[spot + 1] : reach[spot - 1] + 1
            var y = x - diagonal
            while x < lengthX, y < lengthY, isSame(x, y) {
                x += 1
                y += 1
            }
            reach[spot] = x
            if x > lengthX {
                end += 2
            } else if y > lengthY {
                start += 2
            } else if let other {
                let facing = middle + (lengthX - lengthY) - diagonal
                if facing >= 0, facing < other.length, other.reach[facing] != -1 {
                    if isBack {
                        let otherX = other.reach[facing]
                        if otherX >= lengthX - x {
                            return (otherX, middle + otherX - facing)
                        }
                    } else if x >= lengthX - other.reach[facing] {
                        return (x, y)
                    }
                }
            }
            diagonal += 2
        }
        return nil
    }
}
