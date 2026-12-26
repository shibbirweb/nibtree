/// Units of a text that gave way to others. In a list each one's place is where it was after the ones before it.
struct NCodeSwap: Equatable, Sendable {
    let place: Int
    var old: String
    var new: String

    /// What takes it back.
    var reversed: NCodeSwap { NCodeSwap(place: place, old: new, new: old) }

    /// Where a place in the text is after these swaps. One in what went away is at its start, and one where something
    /// was put in stays before it, as CodeMirror moves the caret of another view.
    static func moved(_ place: Int, by swaps: [NCodeSwap]) -> Int {
        swaps.reduce(place) { place, swap in
            if place <= swap.place {
                return place
            }
            let end = swap.place + swap.old.utf16.count
            return place < end ? swap.place : place - end + swap.place + swap.new.utf16.count
        }
    }

    static func moved(_ range: Range<Int>, by swaps: [NCodeSwap]) -> Range<Int> {
        let start = moved(range.lowerBound, by: swaps)
        return start..<max(start, moved(range.upperBound, by: swaps))
    }
}

/// The steps that Undo and Redo of a code editor go through. The text has one history, whichever view of it changed
/// it: macOS would keep one for each view, and let an undo move the caret of the view that made the edit.
struct NCodeHistory {
    struct Step: Equatable {
        var swaps: [NCodeSwap]
        /// The view that made it; nil for the app.
        let view: ObjectIdentifier?
        /// What was selected there before it, and after it when that is not the end of what was put in.
        let before: Range<Int>
        let after: Range<Int>?

        /// The end of what its last swap put in.
        var end: Int { swaps.last.map { $0.place + $0.new.utf16.count } ?? 0 }
    }

    /// Whether an edit joins the step before it, when it goes on where that one ended.
    enum Joining {
        case never
        /// Within CodeMirror's `newGroupDelay`, as keys do.
        case soon
        /// Words that an input method composes.
        case always
    }

    static let most = 1000
    static let groupDelay = Duration.milliseconds(500)

    private(set) var done: [Step] = []
    private(set) var undone: [Step] = []
    private var last: ContinuousClock.Instant?
    private var canJoin = false

    mutating func add(_ step: Step, joining: Joining, at now: ContinuousClock.Instant) {
        guard !step.swaps.isEmpty else {
            return
        }
        undone = []
        if joins(step, joining, now), let index = done.indices.last {
            join(step.swaps, to: index)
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
    mutating func undo() -> Step? {
        canJoin = false
        guard let step = done.popLast() else {
            return nil
        }
        undone.append(step)
        return step
    }

    /// The step to do again now.
    mutating func redo() -> Step? {
        canJoin = false
        guard let step = undone.popLast() else {
            return nil
        }
        done.append(step)
        return step
    }
}
