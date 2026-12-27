/// The small fuzzy matcher for short labels (`src/lib/commands/fuzzy.ts`): the letters of the query must be there in
/// their order. Matches at the start of words and letters next to each other count more, gaps cost a little. Each word
/// of the query matches on its own, so "push git" finds "Git: Push". The core matches the files of a workspace.
struct FuzzyMatch: Equatable, Sendable {
    let score: Double
    /// The places in the target that matched, counted in code points as the core does, in their order.
    let indices: [Int]

    /// Longer ones are cut: labels are short.
    private static let longestTarget = 256
    private static let longestWord = 64
    private static let farthestGap = 6
    private static let none = -Double.infinity

    /// Nil when a word of the query is not in the target. An empty query is in everything.
    init?(_ query: String, in target: String) {
        let trimmed = SettingValues.trimmed(query)
        let words = trimmed.unicodeScalars.split(whereSeparator: SettingValues.isSpace)
        guard !words.isEmpty else {
            score = 0
            indices = []
            return
        }
        let letters = target.unicodeScalars.prefix(Self.longestTarget).map { Letter($0) }
        var total = 0.0
        var matched: Set<Int> = []
        for word in words {
            guard let found = Self.match(word.prefix(Self.longestWord).map { Letter($0) }, in: letters) else {
                return nil
            }
            total += found.score
            matched.formUnion(found.indices)
        }
        total += Self.wholeBonus(trimmed, letters)
        // Of two the same the shorter one: "Save" before "Save Workspace As".
        score = total - Double(letters.count - matched.count) * 0.05
        indices = matched.sorted()
    }

    /// The query as it is at the start of the target, or anywhere in it, beats the same letters apart.
    private static func wholeBonus(_ query: String, _ letters: [Letter]) -> Double {
        let wanted = query.unicodeScalars.flatMap { $0.properties.lowercaseMapping.unicodeScalars }
        let target = letters.flatMap { $0.lower.unicodeScalars }
        guard wanted.count <= target.count else {
            return 0
        }
        if target.starts(with: wanted) {
            return 10
        }
        let isInside = (0...target.count - wanted.count).contains { target[$0...].starts(with: wanted) }
        return isInside ? 2 : 0
    }

    /// The best way to lay one word over the target, letter by letter of the word and place by place of the target.
    private static func match(_ word: [Letter], in letters: [Letter]) -> (score: Double, indices: [Int])? {
        let (rows, count) = (word.count, letters.count)
        guard rows <= count, isInOrder(word, letters) else {
            return nil
        }
        // At row * count + place: the best score with that letter of the word there, and where the one before it is.
        var scores = [Double](repeating: none, count: rows * count)
        var before = [Int](repeating: -1, count: rows * count)
        for place in 0..<count where letters[place].isSame(as: word[0]) {
            scores[place] = points(word[0], at: place, letters) - Double(min(8, place))
        }
        for row in 1..<max(1, rows) {
            // A gap costs at most so much, so of the places further back only the best one counts.
            let window = farthestGap + 1
            var far = (score: none, place: -1)
            for place in row..<count {
                let left = (row - 1) * count + place - window
                if place - window >= row - 1, scores[left] > far.score {
                    far = (scores[left], place - window)
                }
                guard letters[place].isSame(as: word[row]) else {
                    continue
                }
                var best = far.score == none ? far : (score: far.score - Double(farthestGap), place: far.place)
                for last in max(row - 1, place - window + 1)..<place {
                    let score = scores[(row - 1) * count + last]
                    guard score != none else {
                        continue
                    }
                    let gap = place - last - 1
                    let value = score + (gap == 0 ? 6 : -Double(min(farthestGap, gap)))
                    if value > best.score {
                        best = (value, last)
                    }
                }
                if best.place >= 0 {
                    scores[row * count + place] = best.score + points(word[row], at: place, letters)
                    before[row * count + place] = best.place
                }
            }
        }
        let last = (rows - 1) * count
        var end = (score: none, place: -1)
        for place in (rows - 1)..<count where scores[last + place] > end.score {
            end = (scores[last + place], place)
        }
        guard end.place >= 0 else {
            return nil
        }
        var indices: [Int] = []
        var place = end.place
        for row in stride(from: rows - 1, through: 0, by: -1) {
            indices.append(place)
            place = before[row * count + place]
        }
        return (end.score, indices.reversed())
    }

    /// Finds out fast that a word cannot be there.
    private static func isInOrder(_ word: [Letter], _ letters: [Letter]) -> Bool {
        var next = 0
        for letter in letters where next < word.count && letter.isSame(as: word[next]) {
            next += 1
        }
        return next == word.count
    }

    private static func points(_ letter: Letter, at place: Int, _ letters: [Letter]) -> Double {
        16 + placeBonus(place, letters) + (letters[place].scalar == letter.scalar ? 1 : 0)
    }

    /// The start of the target, of a word, or of a hump as in "fooBar".
    private static func placeBonus(_ place: Int, _ letters: [Letter]) -> Double {
        guard place > 0 else {
            return 10
        }
        if letters[place - 1].isSeparator {
            return 8
        }
        return letters[place].isUpper && letters[place - 1].isLowerOrDigit ? 7 : 0
    }

    /// A code point with its small letter, which is a text: "İ" has two code points then. They are compared by those,
    /// as a `String` takes two spellings of an accent for the same.
    private struct Letter {
        let scalar: Unicode.Scalar
        let lower: String
        private let key: UInt64

        init(_ scalar: Unicode.Scalar) {
            self.scalar = scalar
            lower = scalar.properties.lowercaseMapping
            key = lower.unicodeScalars.reduce(0) { $0 << 21 | UInt64($1.value) }
        }

        func isSame(as other: Letter) -> Bool { key == other.key }

        var isSeparator: Bool { " -_/\\.:>([<,@#$".unicodeScalars.contains(scalar) }

        private var isItsUpper: Bool { Letter.isJust(scalar, scalar.properties.uppercaseMapping) }
        private var isItsLower: Bool { Letter.isJust(scalar, lower) }

        var isUpper: Bool { !isItsLower && isItsUpper }
        var isLowerOrDigit: Bool { (!isItsUpper && isItsLower) || ("0"..."9").contains(scalar) }

        private static func isJust(_ scalar: Unicode.Scalar, _ text: String) -> Bool {
            text.unicodeScalars.elementsEqual(CollectionOfOne(scalar))
        }
    }
}
