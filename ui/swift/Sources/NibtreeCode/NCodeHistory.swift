/// Units of a text that gave way to others. In a list each one's place is where it was after the ones before it.
package struct NCodeSwap: Equatable, Sendable {
    package let place: Int
    package var old: String
    package var new: String

    package init(place: Int, old: String, new: String) {
        self.place = place
        self.old = old
        self.new = new
    }

    /// What takes it back.
    package var reversed: NCodeSwap { NCodeSwap(place: place, old: new, new: old) }

    /// Where a place in the text is after these swaps. One in what went away is at its start, and one where something
    /// was put in stays before it, as CodeMirror moves the caret of another view.
    package static func moved(_ place: Int, by swaps: [NCodeSwap]) -> Int {
        swaps.reduce(place) { place, swap in
            if place <= swap.place {
                return place
            }
            let end = swap.place + swap.old.utf16.count
            return place < end ? swap.place : place - end + swap.place + swap.new.utf16.count
        }
    }

    package static func moved(_ range: Range<Int>, by swaps: [NCodeSwap]) -> Range<Int> {
        let start = moved(range.lowerBound, by: swaps)
        return start..<max(start, moved(range.upperBound, by: swaps))
    }
}

/// The steps that Undo and Redo of a code editor go through. The text has one history, whichever view of it changed
/// it: macOS would keep one for each view, and let an undo move the caret of the view that made the edit.
package struct NCodeHistory {
    package struct Step: Equatable {
        package var swaps: [NCodeSwap]
        /// The view that made it; nil for the app.
        package let view: ObjectIdentifier?
        /// The carets there before it, and after it when that is not the end of what was put in.
        package let before: NCodeCarets
        package var after: NCodeCarets?

        package init(swaps: [NCodeSwap], view: ObjectIdentifier?, before: NCodeCarets, after: NCodeCarets?) {
            self.swaps = swaps
            self.view = view
            self.before = before
            self.after = after
        }

        /// The end of what its last swap put in.
        package var end: Int { swaps.last.map { $0.place + $0.new.utf16.count } ?? 0 }
    }

    /// Whether an edit joins the step before it, when it goes on where that one ended.
    package enum Joining: Sendable {
        case never
        /// Within CodeMirror's `newGroupDelay`, as keys do.
        case soon
        /// Words that an input method composes.
        case always
        /// What an input method committed, at the other carets too.
        case rest
    }

    static let most = 1000
    static let groupDelay = Duration.milliseconds(500)

    package private(set) var done: [Step] = []
    package private(set) var undone: [Step] = []
    private var last: ContinuousClock.Instant?
    private var canJoin = false

    package init() {}

    package mutating func add(_ step: Step, joining: Joining, at now: ContinuousClock.Instant) {
        guard !step.swaps.isEmpty else {
            return
        }
        undone = []
        if joins(step, joining, now), let index = done.indices.last {
            join(step.swaps, to: index)
            done[index].after = step.after
        } else {
            done.append(step)
            if done.count > Self.most {
                done.removeFirst(done.count - Self.most)
            }
        }
        canJoin = joining != .never
        last = now
    }

    private func joins(_ step: Step, _ joining: Joining, _ now: ContinuousClock.Instant) -> Bool {
        guard canJoin, joining != .never, let previous = done.last, previous.view == step.view,
            let before = previous.swaps.last, let next = step.swaps.first, let last
        else {
            return false
        }
        if joining == .rest {
            return true
        }
        if !step.before.isSingle {
            // Each caret goes on where it ended.
            return joining == .soon && previous.after == step.before && now - last < Self.groupDelay
        }
        let isTouching = next.place <= before.place + before.new.utf16.count
            && next.place + next.old.utf16.count >= before.place
        return isTouching && (joining == .always || now - last < Self.groupDelay)
    }

    private mutating func join(_ swaps: [NCodeSwap], to index: Int) {
        for swap in swaps {
            let end = done[index].end
            if swap.old.isEmpty, swap.place == end, let last = done[index].swaps.indices.last {
                done[index].swaps[last].new += swap.new
            } else {
                done[index].swaps.append(swap)
            }
        }
    }

    /// The step to take back now.
    package mutating func undo() -> Step? {
        canJoin = false
        guard let step = done.popLast() else {
            return nil
        }
        undone.append(step)
        return step
    }

    /// The step to do again now.
    package mutating func redo() -> Step? {
        canJoin = false
        guard let step = undone.popLast() else {
            return nil
        }
        done.append(step)
        return step
    }
}
