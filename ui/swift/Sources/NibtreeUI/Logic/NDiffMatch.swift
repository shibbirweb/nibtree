import Foundation

/// What two texts share: the parts of `@codemirror/merge`'s diff that compare them.
enum NDiffMatch {
    /// A part both texts have.
    struct Shared: Equatable, Sendable {
        let startA, startB, length: Int

        var swapped: Shared { Shared(startA: startB, startB: startA, length: length) }
    }

    /// Whether `index` is not inside a character of two units.
    static func isWhole(_ text: [UInt16], _ index: Int) -> Bool {
        guard index > 0, index < text.count else {
            return true
        }
        return !UTF16.isLeadSurrogate(text[index - 1]) || !UTF16.isTrailSurrogate(text[index])
    }

    /// How many units both parts start with. CodeMirror finds none when the old part starts at the number the new one
    /// ends at, a slip of its own that is kept for the same answers.
    static func prefix(_ a: [UInt16], _ partA: Range<Int>, _ b: [UInt16], _ partB: Range<Int>) -> Int {
        if partA.isEmpty || partB.isEmpty || partA.lowerBound == partB.upperBound {
            return 0
        }
        let most = min(partA.count, partB.count)
        var count = 0
        while count < most, a[partA.lowerBound + count] == b[partB.lowerBound + count] {
            count += 1
        }
        if count == 0 || count == most {
            return count
        }
        return isWhole(a, partA.lowerBound + count) ? count : count - 1
    }

    /// How many units both parts end with.
    static func suffix(_ a: [UInt16], _ partA: Range<Int>, _ b: [UInt16], _ partB: Range<Int>) -> Int {
        let most = min(partA.count, partB.count)
        var count = 0
        while count < most, a[partA.upperBound - count - 1] == b[partB.upperBound - count - 1] {
            count += 1
        }
        if count == 0 || count == most {
            return count
        }
        return isWhole(a, partA.upperBound - count) ? count : count - 1
    }

    /// Where `needle` (not empty) first is in `hay` from `start`, counted from the start of `hay`.
    static func index(of needle: ArraySlice<UInt16>, in hay: ArraySlice<UInt16>, from start: Int = 0) -> Int? {
        let size = MemoryLayout<UInt16>.stride
        return needle.withUnsafeBytes { needleBytes -> Int? in
            hay.withUnsafeBytes { hayBytes -> Int? in
                guard let key = needleBytes.baseAddress, let base = hayBytes.baseAddress else {
                    return nil
                }
                var from = start * size
                while from + needleBytes.count <= hayBytes.count {
                    guard let found = memmem(base + from, hayBytes.count - from, key, needleBytes.count) else {
                        return nil
                    }
                    let place = base.distance(to: UnsafeRawPointer(found))
                    if place % size == 0 {
                        return place / size
                    }
                    // Two halves of two units: look on from the next unit.
                    from = place + 1
                }
                return nil
            }
        }
    }

    /// A part both have that is at least half as long as the longer one, or nil.
    static func half(_ a: [UInt16], _ partA: Range<Int>, _ b: [UInt16], _ partB: Range<Int>) -> Shared? {
        if partA.count < partB.count {
            return half(b, partB, a, partA)?.swapped
        }
        if partA.count < 4 || partB.count * 2 < partA.count {
            return nil
        }
        return longest(a, partA, b, partB, size: partA.count / 4, least: nil)
    }

    /// A long part both have, found without a full search, or nil.
    static func rough(_ a: [UInt16], _ partA: Range<Int>, _ b: [UInt16], _ partB: Range<Int>) -> Shared? {
        if partA.count < partB.count {
            return longest(b, partB, a, partA, size: partB.count / 6, least: 50)?.swapped
        }
        return longest(a, partA, b, partB, size: partB.count / 6, least: 50)
    }

    /// Looks for pieces of the longer text `a`, `size` long, in `b`, and grows each one found both ways. With `least`
    /// it tries again with pieces half as long, down to that length.
    private static func longest(
        _ a: [UInt16], _ partA: Range<Int>, _ b: [UInt16], _ partB: Range<Int>, size: Int, least: Int?
    ) -> Shared? {
        var size = size
        while size >= least ?? 1 {
            var best: Shared?
            var start = partA.lowerBound + size
            while true {
                if !isWhole(a, start) {
                    start += 1
                }
                var end = start + size
                if !isWhole(a, end) {
                    end += end == start + 1 ? 1 : -1
                }
                if end >= partA.upperBound {
                    break
                }
                var from = 0
                while let found = index(of: a[start..<end], in: b[partB], from: from) {
                    let place = partB.lowerBound + found
                    let after = prefix(a, end..<partA.upperBound, b, (place + end - start)..<partB.upperBound)
                    let before = suffix(a, partA.lowerBound..<start, b, partB.lowerBound..<place)
                    let length = end - start + after + before
                    if length > best?.length ?? 0 {
                        best = Shared(startA: start - before, startB: place - before, length: length)
                    }
                    from = found + 1
                }
                start = end
            }
            if best != nil || least == nil {
                return best
            }
            size /= 2
        }
        return nil
    }
}
