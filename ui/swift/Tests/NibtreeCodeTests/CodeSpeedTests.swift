import Foundation
import NibtreeCode
import Testing

/// The time a long text takes grows with its length, not with the square of it.
@Suite("Code speed", .serialized)
struct CodeSpeedTests {
    #if DEBUG
        private static let lineCounts = (500, 2000)
    #else
        private static let lineCounts = (5000, 20_000)
    #endif

    @Test("a long file takes a time that grows with its length", arguments: Sample.all)
    func files(sample: Sample) throws {
        let sound = try sample.soundSource()
        let lineCount = sound.components(separatedBy: "\n").count - 1
        check(sample.ending, sample.language) { lines in
            String(repeating: sound, count: lines / lineCount + 1)
        }
    }

    /// Tags, quotes and comments in a tag, and brackets.
    @Test(
        "what never ends takes no longer",
        arguments: ["<a>", "<a b=\"", "<a b='c", "<a /* ", "<a>{", "<a b={(", "<a>{(]"])
    func unended(piece: String) {
        check(piece, .tsx) { lines in
            "x = " + String(repeating: piece + "\n", count: lines)
        }
    }

    @Test("closers that nothing waits for take no longer")
    func strayClosers() {
        check("stray closers", .tsx) { lines in
            String(repeating: "(\n", count: lines / 2) + String(repeating: "]\n", count: lines / 2)
        }
    }

    @Test("the measuring finds a work that takes the square")
    func square() {
        // 10 and 160 thousandths of a second.
        let growth = Growth(100, 400) { size in
            Thread.sleep(forTimeInterval: Double(size * size) / 1_000_000)
        }
        #expect(!growth.isSteady, "\(growth)")
    }

    @Test("the measuring forgives a machine that was busy for a while")
    func busy() {
        var longRuns = 0
        // 10 and 40 thousandths of a second, but the first long ones take four times that.
        let growth = Growth(100, 400) { size in
            longRuns += size == 400 ? 1 : 0
            let isBusy = size == 400 && longRuns <= Growth.rounds
            Thread.sleep(forTimeInterval: Double(size) / 10_000 * (isBusy ? 4 : 1))
        }
        #expect(growth.isSteady, "\(growth)")
        #expect(longRuns > Growth.rounds)
    }

    private func check(_ name: String, _ language: NCodeLanguage, _ text: (Int) -> String) {
        let (few, many) = Self.lineCounts
        let (short, long) = (text(few), text(many))
        let growth = Growth(few, many) { lines in
            _ = NCodeHighlight.inks(lines == few ? short : long, of: language)
        }
        print("\(name): \(few) lines in \(growth.short) s, \(many) in \(growth.long) s")
        #expect(growth.isSteady, "\(name): \(growth)")
    }
}

/// The best times of a work for one size and for four times that size.
struct Growth {
    /// Each is timed so often, and more often when that looks too slow.
    static let rounds = 3
    private static let moreRounds = 12

    private(set) var short = Double.infinity
    private(set) var long = Double.infinity

    /// A square would take sixteen times as long.
    var isSteady: Bool { long < max(short, 0.005) * 10 }

    /// Both sizes in turns, so that a machine that is busy for a while slows both.
    init(_ few: Int, _ many: Int, _ work: (Int) -> Void) {
        let clock = ContinuousClock()
        for round in 0..<(Self.rounds + Self.moreRounds) {
            if round == Self.rounds, isSteady {
                return
            }
            short = min(short, clock.measure { work(few) } / .seconds(1))
            long = min(long, clock.measure { work(many) } / .seconds(1))
        }
    }
}
