import NibtreeCode
import Testing

/// The marks on the scroll bar: `layoutTicks` and the marks of `src/lib/editor/scrollMarkers.test.ts`.
@Suite("Marks on the scroll bar")
struct ScrollMarkersTests {
    private let text = (0..<8).map { "line \($0)" }.joined(separator: "\n")
    private let marks = [NCodeLineMark(1..<3, .modified), NCodeLineMark(5..<5, .deleted)]

    /// Lines of ten points on a strip as high as they are, or lower.
    private func ticks(_ marks: [NCodeLineMark], lineCount: Int = 100, track: Double = 1000) -> [NCodeTick] {
        NCodeTick.all(marks, lineCount: lineCount, total: Double(lineCount) * 10, track: track) { line in
            (Double(line) * 10, Double(line + 1) * 10)
        }
    }

    @Test("a tick is as far down as its lines are in the text")
    func places() {
        #expect(
            ticks([NCodeLineMark(10..<12, .added)], track: 500) == [
                NCodeTick(top: 50, height: 10, kind: .added, line: 10)
            ])
    }

    @Test("lines that are gone, and a line of a long text, still have a tick to hit")
    func least() {
        #expect(ticks([NCodeLineMark(10..<10, .deleted)]).map(\.height) == [3])
        #expect(ticks([NCodeLineMark(10..<11, .find)], track: 10).map(\.height) == [3])
    }

    @Test("ticks of one kind that touch are one, others are not")
    func joined() {
        let near = [NCodeLineMark(10..<11, .find), NCodeLineMark(12..<13, .find)]
        #expect(ticks(near, track: 100).count == 1)
        #expect(ticks(near, track: 1000).count == 2)
        #expect(ticks([near[0], NCodeLineMark(11..<12, .added)], track: 100).count == 2)
    }

    @Test("marks past the end are at the last line")
    func end() {
        #expect(ticks([NCodeLineMark(200..<200, .deleted)]).map(\.line) == [99])
        #expect(ticks([NCodeLineMark(98..<300, .added)]).map(\.height) == [20])
    }

    @Test("a tick says what it stands for")
    func words() {
        #expect(NCodeTick(top: 0, height: 3, kind: .modified, line: 11).words == "Modified at line 12")
    }

    // MARK: Edits

    private func moved(_ swap: NCodeSwap) -> [NCodeLineMark] {
        let source = NCodeSource(text, of: .plain)
        var places = NCodeMarkPlaces(marks, starts: source.starts)
        places.move(by: [swap])
        var units = Array(text.utf16)
        units.replaceSubrange(swap.place..<swap.place + swap.old.utf16.count, with: swap.new.utf16)
        let next = NCodeSource(String(decoding: units, as: UTF16.self), of: .plain)
        return places.marks { next.line(at: $0) }
    }

    @Test("they move with edits")
    func edits() {
        #expect(moved(NCodeSwap(place: 9, old: "", new: "x")) == marks)
        // Two lines more at the top push each one down.
        #expect(
            moved(NCodeSwap(place: 0, old: "", new: "a\nb\n")) == [
                NCodeLineMark(3..<5, .modified), NCodeLineMark(7..<7, .deleted),
            ])
    }
}
