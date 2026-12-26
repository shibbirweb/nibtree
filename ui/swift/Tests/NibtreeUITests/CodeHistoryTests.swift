import Testing

@testable import NibtreeUI

/// Undo of a text that several views change.
@Suite("Code history")
struct CodeHistoryTests {
    private let start = ContinuousClock.now

    private func step(_ place: Int, _ old: String, _ new: String) -> NCodeHistory.Step {
        NCodeHistory.Step(
            swaps: [NCodeSwap(place: place, old: old, new: new)], view: nil, before: place..<place, after: nil)
    }

    private func history(_ steps: [(NCodeHistory.Step, NCodeHistory.Joining, Int)]) -> NCodeHistory {
        var history = NCodeHistory()
        for (step, joining, milliseconds) in steps {
            history.add(step, joining: joining, at: start + .milliseconds(milliseconds))
        }
        return history
    }

    @Test("keys that follow each other soon are one step; a pause, another place or a command begins a new one")
    func joining() {
        let typed = history([(step(0, "", "a"), .soon, 0), (step(1, "", "b"), .soon, 100)])
        #expect(typed.done.map(\.swaps) == [[NCodeSwap(place: 0, old: "", new: "ab")]])
        #expect(history([(step(0, "", "a"), .soon, 0), (step(1, "", "b"), .soon, 600)]).done.count == 2)
        #expect(history([(step(0, "", "a"), .soon, 0), (step(9, "", "b"), .soon, 100)]).done.count == 2)
        #expect(history([(step(0, "", "a"), .never, 0), (step(1, "", "b"), .soon, 100)]).done.count == 2)
        #expect(history([(step(0, "", "k"), .soon, 0), (step(0, "k", "か"), .always, 5000)]).done.count == 1)
        let deleted = history([(step(5, "x", ""), .soon, 0), (step(4, "y", ""), .soon, 100)])
        #expect(deleted.done.map(\.swaps.count) == [2])
    }

    @Test("undo and redo go back and forth, and an edit ends the redo")
    func steps() {
        var history = self.history([(step(0, "", "a"), .never, 0), (step(1, "", "b"), .never, 1)])
        let undone = history.undo()
        #expect(undone?.swaps.first?.new == "b")
        #expect(history.undone.count == 1)
        let redone = history.redo()
        #expect(redone?.end == 2)
        let nothing = history.redo()
        #expect(nothing == nil)
        _ = history.undo()
        history.add(step(1, "", "c"), joining: .soon, at: start)
        #expect(history.undone.isEmpty && history.done.count == 2)
        let last = [history.undo(), history.undo(), history.undo()]
        #expect(last.map { $0 == nil } == [false, false, true])
    }

    @Test("a place stays on its text")
    func places() {
        let swaps = [NCodeSwap(place: 10, old: "abc", new: ""), NCodeSwap(place: 2, old: "", new: "12")]
        let moved = [0, 2, 3, 10, 12, 13, 20].map { (place: Int) -> Int in NCodeSwap.moved(place, by: swaps) }
        #expect(moved == [0, 2, 5, 12, 12, 12, 19])
        let range = NCodeSwap.moved(2..<12, by: swaps)
        #expect(range == 2..<12)
    }
}
