import Testing

@testable import NibtreeKit

/// The cases of `doubleShift.test.ts`, with keys as macOS tells of them: Shift says only that it changed.
@Suite("Double Shift")
struct DoubleShiftTests {
    private enum Step {
        case down(Double, key: UInt16 = 56, other: Bool = false, composing: Bool = false)
        case up(Double, key: UInt16 = 56, other: Bool = false)
        /// The key goes up while the other Shift is still held.
        case upOfTwo(Double, key: UInt16)
        case letter
    }

    private func tap(_ start: Double, for time: Double = 0.06, key: UInt16 = 56) -> [Step] {
        [.down(start, key: key), .up(start + time, key: key)]
    }

    /// The places of the steps that open the popup.
    private func fired(_ steps: [Step]) -> [Int] {
        var detector = DoubleShift()
        return steps.enumerated().compactMap { index, step in
            switch step {
            case .down(let time, let key, let other, let composing):
                return detector.changed(
                    key: key, isShiftDown: true, isOtherHeld: other, isComposing: composing, at: time) ? index : nil
            case .up(let time, let key, let other):
                return detector.changed(key: key, isShiftDown: false, isOtherHeld: other, at: time) ? index : nil
            case .upOfTwo(let time, let key):
                return detector.changed(key: key, isShiftDown: true, isOtherHeld: false, at: time) ? index : nil
            case .letter:
                detector.spoil()
                return nil
            }
        }
    }

    @Test("the second of two quick taps opens, with either key")
    func twice() {
        #expect(fired(tap(0) + tap(0.15)) == [3])
        #expect(fired(tap(0) + tap(0.15, key: 60)) == [3])
        #expect(fired(tap(0)) == [])
        #expect(fired(tap(0) + tap(0.5)) == [])
        #expect(fired(tap(0) + tap(0.15) + tap(0.3)) == [3])
        #expect(fired(tap(0) + tap(0.15) + tap(0.3) + tap(0.45)) == [3, 7])
    }

    @Test("a letter with it or between the taps, as in \"AB\", is typing")
    func typing() {
        let capital: [Step] = [.down(0.15), .letter, .up(0.21)]
        #expect(fired(capital + tap(0.3)) == [])
        #expect(fired(tap(0) + capital) == [])
        #expect(fired(tap(0) + [.letter] + tap(0.15)) == [])
        #expect(fired([.down(0), .letter, .letter, .up(0.1), .down(0.15), .letter, .up(0.2)]) == [])
    }

    @Test("neither held long nor with another key")
    func held() {
        #expect(fired(tap(0, for: 0.6) + tap(0.7)) == [])
        #expect(fired([.down(0, other: true), .up(0.05, other: true)] + tap(0.12)) == [])
        #expect(fired(tap(0) + [.down(0.15, other: true), .up(0.2, other: true)]) == [])
        // Command itself says that it changed too.
        #expect(fired(tap(0) + [.down(0.08, key: 55), .up(0.1, key: 55)] + tap(0.15)) == [])
    }

    @Test("not while an input method composes")
    func composing() {
        #expect(fired(tap(0) + [.down(0.15, composing: true), .up(0.18)] + tap(0.2)) == [])
    }

    @Test("both keys held at once are one tap")
    func both() {
        let two: [Step] = [.down(0), .down(0.03, key: 60), .upOfTwo(0.06, key: 56), .up(0.08, key: 60)]
        #expect(fired(two) == [])
        #expect(fired(two + tap(0.2)) == [])
        #expect(fired(two + tap(0.2) + tap(0.35)) == [7])
    }

    @Test("starts anew after the window lost the keyboard")
    func reset() {
        var detector = DoubleShift()
        func tap(_ time: Double) -> Bool {
            _ = detector.changed(key: 56, isShiftDown: true, isOtherHeld: false, at: time)
            return detector.changed(key: 56, isShiftDown: false, isOtherHeld: false, at: time + 0.05)
        }
        let first = tap(0)
        detector.reset()
        let (second, third) = (tap(0.1), tap(0.2))
        #expect([first, second, third] == [false, false, true])
        // A key that was held when the window lost it: its end is no tap.
        _ = detector.changed(key: 56, isShiftDown: true, isOtherHeld: false, at: 1)
        detector.reset()
        let end = detector.changed(key: 56, isShiftDown: false, isOtherHeld: false, at: 1.05)
        let next = tap(1.1)
        #expect([end, next] == [false, false])
    }
}
