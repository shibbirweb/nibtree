/// What one view of a text hides, as ranges of its units: from behind the `{` of a block to before its `}`. The text
/// itself keeps them. Folds may be in others.
package struct NCodeFolds: Equatable, Sendable {
    /// In the order of the text, an outer one before those in it.
    package private(set) var all: [Range<Int>] = []
    /// What is out of view: the outermost ones. Two that meet stay two, each with a sign of its own.
    package private(set) var hidden: [Range<Int>] = []

    package init(_ folds: [Range<Int>] = []) {
        set(folds)
    }

    package var isEmpty: Bool { all.isEmpty }

    private mutating func set(_ folds: [Range<Int>]) {
        all = folds.filter { !$0.isEmpty }.sorted(by: Self.isBefore)
        hidden = []
        for fold in all {
            guard let last = hidden.last, fold.lowerBound < last.upperBound else {
                hidden.append(fold)
                continue
            }
            if fold.upperBound > last.upperBound {
                hidden[hidden.count - 1] = last.lowerBound..<fold.upperBound
            }
        }
    }

    private static func isBefore(_ one: Range<Int>, _ other: Range<Int>) -> Bool {
        (one.lowerBound, -one.upperBound) < (other.lowerBound, -other.upperBound)
    }

    // MARK: Changing them

    package mutating func add(_ folds: [Range<Int>]) {
        let known = Set(all)
        set(all + folds.filter { !known.contains($0) })
    }

    /// Opens those that `isGone` says. Returns the ones that were there.
    package mutating func open(where isGone: (Range<Int>) -> Bool) -> [Range<Int>] {
        let gone = all.filter(isGone)
        if !gone.isEmpty {
            set(all.filter { !isGone($0) })
        }
        return gone
    }

    /// Opens every fold a place is in, also the inner ones.
    package mutating func open(at place: Int) -> [Range<Int>] {
        guard hiding(place) != nil else {
            return []
        }
        return open { $0.lowerBound < place && place < $0.upperBound }
    }

    // MARK: Asking

    /// The index of the last hidden range that begins at a place or before it.
    private func index(before place: Int) -> Int? {
        var (low, high) = (0, hidden.count)
        while low < high {
            let middle = (low + high) / 2
            if hidden[middle].lowerBound <= place {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low > 0 ? low - 1 : nil
    }

    /// The hidden range that has the unit at a place.
    package func covering(_ unit: Int) -> Range<Int>? {
        index(before: unit).map { hidden[$0] }.flatMap { $0.contains(unit) ? $0 : nil }
    }

    /// The first hidden range that begins behind a place.
    package func next(after place: Int) -> Range<Int>? {
        let index = index(before: place).map { $0 + 1 } ?? 0
        return index < hidden.count ? hidden[index] : nil
    }

    /// The hidden range a caret at a place would be in, not at one of its ends.
    package func hiding(_ place: Int) -> Range<Int>? {
        covering(place).flatMap { $0.lowerBound < place ? $0 : nil }
    }

    /// The hidden ranges that touch a range.
    package func hidden(in range: Range<Int>) -> ArraySlice<Range<Int>> {
        var start = index(before: range.lowerBound) ?? 0
        while start < hidden.count, hidden[start].upperBound < range.lowerBound {
            start += 1
        }
        var end = start
        while end < hidden.count, hidden[end].lowerBound <= range.upperBound {
            end += 1
        }
        return hidden[start..<end]
    }

    /// The parts of a range that show.
    package func shown(in range: Range<Int>) -> [Range<Int>] {
        var (parts, start): ([Range<Int>], Int) = ([], range.lowerBound)
        for fold in hidden(in: range) {
            if fold.lowerBound > start {
                parts.append(start..<min(fold.lowerBound, range.upperBound))
            }
            start = max(start, fold.upperBound)
        }
        if start < range.upperBound || parts.isEmpty {
            parts.append(min(start, range.upperBound)..<range.upperBound)
        }
        return parts
    }

    /// Where a caret goes that moved into a fold: over it.
    package func over(_ place: Int, isForward: Bool) -> Int {
        guard let fold = hiding(place) else {
            return place
        }
        return isForward ? fold.upperBound : fold.lowerBound
    }

    // MARK: Edits

    /// Moves them with the text. What is typed at an end stays outside. With `opens`, for the view that makes the
    /// edit, one that is changed inside opens. Returns whether what is hidden must be read again.
    package mutating func move(by swaps: [NCodeSwap], opens: Bool) -> Bool {
        guard !all.isEmpty else {
            return false
        }
        // Swaps in one direction are one change of the text. Others are made one after the other.
        let steps = NCodeChanges(swaps: swaps).map { [$0] } ?? swaps.compactMap { NCodeChanges(swaps: [$0]) }
        return steps.reduce(false) { isOther, step in move(by: step, opens: opens) || isOther }
    }

    private mutating func move(by changes: NCodeChanges, opens: Bool) -> Bool {
        var isOther = false
        let next = all.compactMap { fold -> Range<Int>? in
            let isInside = changes.isChanged(inside: fold)
            isOther = isOther || isInside
            guard !isInside || !opens else {
                return nil
            }
            let (start, end) = (changes.moved(fold.lowerBound, after: true), changes.moved(fold.upperBound))
            return start < end ? start..<end : nil
        }
        set(next)
        return isOther
    }
}

extension NCodeChanges {
    /// One of them changes units of a range, or puts something between them.
    fileprivate func isChanged(inside range: Range<Int>) -> Bool {
        var (low, high) = (0, all.count)
        while low < high {
            let middle = (low + high) / 2
            if all[middle].range.upperBound <= range.lowerBound {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low < all.count && all[low].range.lowerBound < range.upperBound
    }
}
