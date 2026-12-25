/// Makes a plain diff good to read: `normalize` and `makePresentable` of `@codemirror/merge`.
enum NDiffTidy {
    /// The most characters a change grows by to reach the end of a word.
    private static let maxScan = 8

    /// Joins changes less than `gap` units apart.
    private static func joined(_ changes: [NDiffChange], gap: Int) -> [NDiffChange] {
        var joined: [NDiffChange] = []
        for change in changes {
            if let last = joined.last, last.toA > change.fromA - gap, last.toB > change.fromB - gap {
                joined[joined.count - 1] = NDiffChange(last.fromA, change.toA, last.fromB, change.toB)
            } else {
                joined.append(change)
            }
        }
        return joined
    }

    /// Cuts what both sides of a change share, and moves an insertion or a deletion over the equal text beside it when
    /// that joins it to the next change.
    static func normalized(_ found: [NDiffChange], _ a: [UInt16], _ b: [UInt16]) -> [NDiffChange] {
        var changes = found
        while true {
            changes = joined(changes, gap: 1)
            var hasMoved = false
            for index in changes.indices {
                var change = changes[index]
                let prefix = NDiffMatch.prefix(a, change.fromA..<change.toA, b, change.fromB..<change.toB)
                change.fromA += prefix
                change.fromB += prefix
                let suffix = NDiffMatch.suffix(a, change.fromA..<change.toA, b, change.fromB..<change.toB)
                change.toA -= suffix
                change.toB -= suffix
                changes[index] = change
                if change.lengthA > 0 && change.lengthB > 0 {
                    continue
                }
                let before = change.fromA - (index > 0 ? changes[index - 1].toA : 0)
                let after = (index < changes.count - 1 ? changes[index + 1].fromA : a.count) - change.toA
                if before == 0 || after == 0 {
                    continue
                }
                let text = change.lengthA > 0 ? a[change.fromA..<change.toA] : b[change.fromB..<change.toB]
                if before <= text.count, a[(change.fromA - before)..<change.fromA] == text.suffix(before) {
                    changes[index] = change.moved(-before, -before)
                    hasMoved = true
                } else if after <= text.count, a[change.toA..<(change.toA + after)] == text.prefix(after) {
                    changes[index] = change.moved(after, after)
                    hasMoved = true
                }
            }
            if !hasMoved {
                return changes
            }
        }
    }

    /// Grows changes to whole words, moves inserted and deleted lines to where lines start, and joins changes that are
    /// almost next to each other.
    static func presentable(_ found: [NDiffChange], _ a: [UInt16], _ b: [UInt16]) -> [NDiffChange] {
        var changes = found
        var last = 0
        for index in changes.indices {
            let change = changes[index]
            if (change.lengthA > 0 && change.lengthB > 0) || change.lengthA > 3 || change.lengthB > 3 {
                let next = index == changes.count - 1 ? a.count : changes[index + 1].fromA
                changes[index] = presentable(change, a, b, from: last, to: next)
            }
            last = changes[index].toA
        }
        return joined(changes, gap: 3)
    }

    /// One change, which may move or grow between `from` and `to` in the old text.
    private static func presentable(
        _ found: NDiffChange, _ a: [UInt16], _ b: [UInt16], from: Int, to: Int
    ) -> NDiffChange {
        var change = found
        let (lengthA, lengthB) = (change.lengthA, change.lengthB)
        let (roomBefore, roomAfter) = (change.fromA - from, to - change.toA)
        var start = wordStart(a, change.fromA, room: roomBefore)
        var end = wordEnd(a, change.toA, room: roomAfter)
        var (before, after) = (change.fromA - start, end - change.toA)

        // An insertion or a deletion inside words on both sides may fit between the words.
        if (lengthA == 0 || lengthB == 0) && before > 0 && after > 0 {
            let text = lengthA > 0 ? a[change.fromA..<change.toA] : b[change.fromB..<change.toB]
            if text.count > before, a[start..<change.fromA] == text.suffix(before) {
                change = NDiffChange(start, start + lengthA, change.fromB - before, change.toB - before)
                start = change.fromA
                end = wordEnd(a, change.toA, room: to - change.toA)
            } else if text.count > after, a[change.toA..<end] == text.prefix(after) {
                change = NDiffChange(end - lengthA, end, change.fromB + after, change.toB + after)
                end = change.toA
                start = wordStart(a, change.fromA, room: change.fromA - from)
            }
            before = change.fromA - start
            after = end - change.toA
        }
        if before > 0 || after > 0 {
            return NDiffChange(change.fromA - before, change.toA + after, change.fromB - before, change.toB + after)
        }
        if lengthA == 0 {
            let step = lineStep(b, change.fromB..<change.toB, before: roomBefore, after: roomAfter)
            return change.moved(step, step)
        }
        if lengthB == 0 {
            let step = lineStep(a, change.fromA..<change.toA, before: roomBefore, after: roomAfter)
            return change.moved(step, step)
        }
        return change
    }

    /// How far to move inserted or deleted text so it starts or ends at a line's start; 0 when it cannot.
    private static func lineStep(_ text: [UInt16], _ part: Range<Int>, before: Int, after: Int) -> Int {
        guard let first = part.first(where: { text[$0] == .newline }),
            let newline = part.last(where: { text[$0] == .newline })
        else {
            return 0
        }
        let head = first - part.lowerBound
        if head <= after, part.upperBound + head <= text.count,
            text[part.lowerBound..<first] == text[part.upperBound..<(part.upperBound + head)] {
            return head
        }
        let tail = part.upperBound - (newline + 1)
        if tail <= before, part.lowerBound >= tail,
            text[(part.lowerBound - tail)..<part.lowerBound] == text[(newline + 1)..<part.upperBound] {
            return -tail
        }
        return 0
    }

    // MARK: Words

    /// Letters and digits. CodeMirror's test for the first ones leaves out "0", so this does too.
    private static func isPlainWord(_ unit: UInt16) -> Bool {
        unit > 48 && unit < 58 || unit > 64 && unit < 91 || unit > 96 && unit < 123
    }

    private static func isWord(_ units: ArraySlice<UInt16>) -> Bool {
        guard let scalar = String(decoding: units, as: UTF16.self).unicodeScalars.first else {
            return false
        }
        switch scalar.properties.generalCategory {
        case .decimalNumber, .letterNumber, .otherNumber: return true
        default: return scalar.properties.isAlphabetic
        }
    }

    /// The units of the word character after `index`, 0 when there is none.
    private static func wordAfter(_ text: [UInt16], _ index: Int) -> Int {
        guard index < text.count else {
            return 0
        }
        if text[index] < 192 {
            return isPlainWord(text[index]) ? 1 : 0
        }
        let size = UTF16.isLeadSurrogate(text[index]) && index < text.count - 1 ? 2 : 1
        return isWord(text[index..<(index + size)]) ? size : 0
    }

    /// The units of the word character before `index`, 0 when there is none.
    private static func wordBefore(_ text: [UInt16], _ index: Int) -> Int {
        guard index > 0 else {
            return 0
        }
        let unit = text[index - 1]
        if unit < 192 {
            return isPlainWord(unit) ? 1 : 0
        }
        let size = UTF16.isTrailSurrogate(unit) && index > 1 ? 2 : 1
        return isWord(text[(index - size)..<index]) ? size : 0
    }

    /// The end of the word that `index` is in, or `index` when it is in none or the word goes on too long.
    private static func wordEnd(_ text: [UInt16], _ index: Int, room: Int) -> Int {
        guard index < text.count, wordBefore(text, index) > 0 else {
            return index
        }
        var spot = index
        for _ in 0..<maxScan {
            let size = wordAfter(text, spot)
            if size == 0 || spot + size > index + room {
                return spot
            }
            spot += size
        }
        return index
    }

    private static func wordStart(_ text: [UInt16], _ index: Int, room: Int) -> Int {
        guard index > 0, wordAfter(text, index) > 0 else {
            return index
        }
        var spot = index
        for _ in 0..<maxScan {
            let size = wordBefore(text, spot)
            if size == 0 || spot - size < index - room {
                return spot
            }
            spot -= size
        }
        return index
    }
}
