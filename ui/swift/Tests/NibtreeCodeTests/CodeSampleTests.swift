import Foundation
import NibtreeCode
import Testing

/// The samples against what the current app colors in them, and code that is broken in every way.
@Suite("Code samples")
struct CodeSampleTests {
    #if DEBUG
        /// The macOS job runs these without optimization, where every place would take minutes.
        private static let step = 41
        private static let lineCounts = (500, 2000)
    #else
        private static let step = 1
        private static let lineCounts = (5000, 20_000)
    #endif

    @Test("every unit has the web's color", arguments: Sample.all)
    func colors(sample: Sample) throws {
        let differences = try sample.differences()
        #expect(differences.isEmpty, "\(differences.count) lines:\n\(differences.joined(separator: "\n"))")
    }

    @Test("scripts with tags in them: what differs is printed", arguments: Sample.withTags)
    func tags(sample: Sample) throws {
        let differences = try sample.differences()
        print("\(sample.ending): \(differences.count) lines differ\n\(differences.joined(separator: "\n"))")
    }

    @Test("a sample cut anywhere has an ink for each unit", arguments: Sample.all)
    func pieces(sample: Sample) throws {
        let units = Array(try sample.source().utf16)
        for stop in stride(from: 0, through: units.count, by: Self.step) {
            let piece = String(decoding: units[..<stop], as: UTF16.self)
            // One check for each piece would cost more than the colors.
            if NCodeHighlight.inks(piece, of: sample.language).count != piece.utf16.count {
                Issue.record("cut at \(stop)")
            }
        }
    }

    @Test("any units at all have their inks", arguments: NCodeLanguage.allCases)
    func noise(language: NCodeLanguage) {
        var seed: UInt64 = 20_261_227
        func next(_ limit: Int) -> Int {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int(seed >> 33) % limit
        }
        let words = [
            "<?php ", "?>", "<?", "\"", "'", "`", "{$", "${", "}", "{", "(", ")", "[", "]", "<", ">", "</", "/*", "*/",
            "//", "#", "--", "-", "?", ":", ": ", "::", "->", "=>", "=", "&", "|", "*", "@", "\\", "\n", "\n  ", " ",
            "a", "B", "class ", "function ", "func ", "type ", "struct ", "enum ", "case ", "template<", "operator",
            "new ", "if ", "return ", "1", "0x", "1e", ".", ",", ";", "R\"(", "<<<A\n", "é", "🌳", "---\n",
            "- ", "|\n", "u8", "typedef ", "extends ", "import ", "for ", "switch ", "catch(", "~", "...",
            "<!--", "&amp;",
        ]
        for _ in 0..<(400 / Self.step + 40) {
            let text = (0..<next(60)).map { _ in words[next(words.count)] }.joined()
            #expect(NCodeHighlight.inks(text, of: language).count == text.utf16.count)
        }
    }

    @Test("brackets in brackets do not use up the stack", arguments: NCodeLanguage.allCases)
    func deep(language: NCodeLanguage) {
        for opener in ["(", "[", "{", "<", "f(", "{a: ", "x = [", "a<", "if (", "- ", "> ", "[a](", "!", "*"] {
            let text = String(repeating: opener, count: 3000)
            #expect(NCodeHighlight.inks(text, of: language).count == text.utf16.count)
        }
    }

    @Test("a long file takes a time that grows with its length", arguments: Sample.all)
    func speed(sample: Sample) throws {
        let sound = try sample.soundSource()
        let lineCount = sound.components(separatedBy: "\n").count - 1
        func seconds(_ lines: Int) -> Double {
            let text = String(repeating: sound, count: lines / lineCount + 1)
            let clock = ContinuousClock()
            // The best of three: other tests run at the same time.
            let times = (0..<3).map { _ in clock.measure { _ = NCodeHighlight.inks(text, of: sample.language) } }
            return (times.min() ?? .zero) / .seconds(1)
        }
        let (short, long) = (seconds(Self.lineCounts.0), seconds(Self.lineCounts.1))
        print("\(sample.ending): \(Self.lineCounts.0) lines in \(short) s, \(Self.lineCounts.1) in \(long) s")
        // Four times the lines: a square would take sixteen times as long.
        #expect(long < short * 10)
    }
}
