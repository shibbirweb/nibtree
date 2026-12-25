import Testing

@testable import NibtreeUI

@Suite("TextDiff")
struct TextDiffTests {
    private func changes(_ old: String, _ new: String) -> [NDiffChange] {
        NTextDiff.changes(from: Array(old.utf16), to: Array(new.utf16))
    }

    @Test("equal texts have no changes, and an empty one is a single change")
    func plain() {
        #expect(changes("", "").isEmpty)
        #expect(changes("same", "same").isEmpty)
        #expect(changes("", "new") == [NDiffChange(0, 0, 0, 3)])
        #expect(changes("old", "") == [NDiffChange(0, 3, 0, 0)])
    }

    @Test("a text put around another one is two insertions")
    func around() {
        let found = changes("const port = 3000;", "const port = Number(env.PORT ?? 3000);")
        #expect(found == [NDiffChange(13, 13, 13, 32), NDiffChange(17, 17, 36, 37)])
    }

    @Test("a longer change grows to the whole word, a short one does not")
    func words() {
        #expect(changes("foobarbaz()", "foo()") == [NDiffChange(0, 9, 0, 3)])
        #expect(changes("let colour", "let color") == [NDiffChange(8, 9, 8, 8)])
    }

    @Test("a change never cuts a character of two units")
    func wholeCharacters() {
        // Both start with the same first unit.
        #expect(changes("a\u{1F600}b", "a\u{1F601}b") == [NDiffChange(1, 3, 1, 3)])
    }

    @Test("a part is found only where whole units match")
    func search() {
        let hay: [UInt16] = [0x0101, 0x0102, 0x0201, 0x0102]
        #expect(NDiffMatch.index(of: [0x0102][...], in: hay[...]) == 1)
        #expect(NDiffMatch.index(of: [0x0102][...], in: hay[...], from: 2) == 3)
        #expect(NDiffMatch.index(of: [0x0201, 0x0102][...], in: hay[...]) == 2)
        #expect(NDiffMatch.index(of: [0x0103][...], in: hay[...]) == nil)
        #expect(NDiffMatch.index(of: [0x0101][...], in: hay[2...]) == nil)
    }

    /// The parts between the changes are equal, and the changes are in order.
    private func holds(_ old: [UInt16], _ new: [UInt16]) -> Bool {
        var (lastA, lastB) = (0, 0)
        for change in NTextDiff.changes(from: old, to: new) {
            guard lastA <= change.fromA, lastB <= change.fromB, change.fromA <= change.toA,
                change.fromB <= change.toB, old[lastA..<change.fromA] == new[lastB..<change.fromB]
            else {
                return false
            }
            (lastA, lastB) = (change.toA, change.toB)
        }
        return old[lastA...] == new[lastB...]
    }

    @Test("what is not marked is equal, also in texts with little in common and in long ones")
    func random() {
        var seed: UInt64 = 7
        func next(_ limit: Int) -> Int {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((seed >> 33) % UInt64(limit))
        }
        let letters = Array("ab c\nd01\u{E9}".utf16)
        for size in [3, 12, 60, 400, 3000] {
            for _ in 0..<12 {
                let old = (0..<size).map { _ in letters[next(letters.count)] }
                var new = old
                for _ in 0..<(1 + next(size)) {
                    if next(2) == 0, !new.isEmpty {
                        new.remove(at: next(new.count))
                    } else {
                        new.insert(letters[next(letters.count)], at: next(new.count + 1))
                    }
                }
                #expect(holds(old, new))
            }
        }
    }
}
