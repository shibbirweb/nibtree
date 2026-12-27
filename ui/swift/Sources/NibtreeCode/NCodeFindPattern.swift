import Foundation

/// A JavaScript pattern that macOS searches with. Everything the two read in another way is written out: what `\d`,
/// `\s` and `.` are, where a line ends, a group that has no text yet, how far a lookbehind goes. What cannot be said
/// to macOS is a problem with its reason, never another result.
struct NCodeFindPattern: Sendable {
    /// A pattern written for macOS, with the numbers its groups have there.
    struct Written: @unchecked Sendable {
        let expression: NSRegularExpression
        /// Of the groups of the JavaScript pattern, from 1.
        let groups: [Group]
    }

    struct Group {
        let number: Int
        /// Empty groups at the start of each repeated part it is in. JavaScript forgets its groups there, macOS keeps
        /// their last text: one from before such a start has none.
        let starts: [Int]
    }

    /// Whether it goes over the ends of lines, as CodeMirror decides it. Others see one line at a time.
    let goesOverLines: Bool
    let groupCount: Int
    /// A lookbehind without an end is written for the longest line, as macOS wants to know how far to go.
    let looksBehind: Bool
    private let node: NCodeFindNode
    private let names: [String: Int]
    private let ignoresCase: Bool

    init(_ pattern: String, ignoresCase: Bool) throws {
        (node, groupCount, names) = try NCodePatternReader.read(pattern, ignoresCase: ignoresCase)
        self.ignoresCase = ignoresCase
        looksBehind = pattern.contains("(?<=") || pattern.contains("(?<!")
        goesOverLines = Self.goesOverLines(pattern)
        // Says now what macOS does not take.
        _ = try written(longestLine: 100)
    }

    /// `/\\[sWDnr]|\n|\r|\[\^/` of `RegExpCursor`.
    private static func goesOverLines(_ pattern: String) -> Bool {
        ["\\s", "\\W", "\\D", "\\n", "\\r", "\n", "\r", "[^"].contains { pattern.contains($0) }
    }

    func written(longestLine: Int) throws -> Written {
        var writer = NCodePatternWriter(names: names, longest: max(1, longestLine), root: node)
        let pattern = try writer.write(node)
        do {
            return Written(
                expression: try NSRegularExpression(pattern: pattern, options: ignoresCase ? .caseInsensitive : []),
                groups: writer.groups(count: groupCount))
        } catch {
            throw NCodeFindProblem("macOS cannot search for this pattern")
        }
    }
}

/// Writes the parts of a pattern for macOS, and counts its groups, which get others between them.
struct NCodePatternWriter {
    private static let word = "[\(NCodeFindSets.words)]"

    private let names: [String: Int]
    private let longest: Int
    /// The groups that surely have a text when the pattern matched.
    private let certain: Set<Int>
    private var asked: Set<Int> = []
    private var count = 0
    private var numbers: [Int: Int] = [:]
    private var starts: [Int: [Int]] = [:]
    /// An empty group in one that is asked for by `\1`: it says whether that one has a text.
    private var signs: [Int: Int] = [:]
    private var closed: Set<Int> = []
    /// The starts of the repeated parts around what is written.
    private var loops: [Int] = []
    private var isBehind = false

    init(names: [String: Int], longest: Int, root: NCodeFindNode) {
        self.names = names
        self.longest = longest
        certain = Set(root.groups.filter(\.isCertain).map(\.number))
        find(root)
    }

    private mutating func find(_ node: NCodeFindNode) {
        switch node {
        case .back(let number): asked.insert(number)
        case .backToName(let name): asked.formUnion(names[name].map { [$0] } ?? [])
        case .sequence(let parts), .choice(let parts): parts.forEach { find($0) }
        case .group(let part, _), .look(let part, _, _), .loop(let part, _, _, _): find(part)
        case .one, .lineStart, .lineEnd, .boundary: break
        }
    }

    func groups(count: Int) -> [NCodeFindPattern.Group] {
        (0..<count).map { NCodeFindPattern.Group(number: numbers[$0 + 1] ?? 0, starts: starts[$0 + 1] ?? []) }
    }

    private mutating func open() -> Int {
        count += 1
        return count
    }

    mutating func write(_ node: NCodeFindNode) throws -> String {
        switch node {
        case .one(let set): return set
        case .lineStart: return "(?<![^\(NCodeFindSets.ends)])"
        case .lineEnd: return "(?![^\(NCodeFindSets.ends)])"
        case .boundary(let isOne):
            let (before, after) = ("(?<=\(Self.word))", "(?=\(Self.word))")
            let (notBefore, notAfter) = ("(?<!\(Self.word))", "(?!\(Self.word))")
            return isOne
                ? "(?:\(before)\(notAfter)|\(notBefore)\(after))"
                : "(?:\(before)\(after)|\(notBefore)\(notAfter))"
        case .sequence(let parts): return try parts.map { try write($0) }.joined()
        case .choice(let parts):
            let ways = try parts.map { try write($0) }
            return "(?:\(ways.joined(separator: "|")))"
        case .group(let part, let number): return try group(part, number)
        case .look(let part, let isAhead, let isNegative):
            return try look(part, isAhead: isAhead, isNegative: isNegative)
        case .back(let number): return try back(to: number)
        case .backToName(let name): return try back(to: names[name] ?? 0)
        case .loop(let part, let least, let most, let isLazy):
            return try loop(part, least: least, most: most, isLazy: isLazy)
        }
    }

    private mutating func group(_ part: NCodeFindNode, _ number: Int?) throws -> String {
        guard let number else {
            let written = try write(part)
            return "(?:\(written))"
        }
        numbers[number] = open()
        starts[number] = loops
        var sign = ""
        if asked.contains(number) {
            signs[number] = open()
            sign = "()"
        }
        let written = try write(part)
        closed.insert(number)
        return "(\(sign)\(written))"
    }

    private mutating func look(_ part: NCodeFindNode, isAhead: Bool, isNegative: Bool) throws -> String {
        let last = isBehind
        isBehind = isBehind || !isAhead
        defer { isBehind = last }
        // JavaScript reads it from its end, macOS from its start: the groups may share the text in another way.
        if !isAhead, !part.groups.isEmpty, part.hasWays {
            throw NCodeFindProblem("A group in (?<= or (?<! must always be as long")
        }
        let written = try write(part)
        return "(?\(isAhead ? "" : "<")\(isNegative ? "!" : "=")\(written))"
    }

    private mutating func back(to number: Int) throws -> String {
        if isBehind {
            throw NCodeFindProblem("\\\(number) does not work in (?<= or (?<!")
        }
        // It has no text yet, and matches nothing then.
        guard closed.contains(number), let group = numbers[number], let sign = signs[number] else {
            return "(?:)"
        }
        guard starts[number]?.isEmpty ?? true else {
            throw NCodeFindProblem("\\\(number) does not work for a group that a repeated part may leave out")
        }
        // In a group of its own, or a digit behind it would be part of the number.
        return certain.contains(number) ? "(?:\\\(group))" : "(?:\\\(group)|(?!\\\(sign)))"
    }

    private mutating func loop(
        _ part: NCodeFindNode, least: Int, most: Int?, isLazy: Bool
    ) throws -> String {
        var start = ""
        let repeats = most.map { $0 > 1 } ?? true
        let forgets = repeats && part.groups.contains { !$0.isCertain }
        if forgets {
            loops.append(open())
            start = "()"
        }
        let written = try write(part)
        if forgets {
            loops.removeLast()
        }
        let times: String
        switch (least, most) {
        case (0, 1): times = "?"
        case (_, nil) where isBehind: times = "{\(least),\(max(least, longest))}"
        case (0, nil): times = "*"
        case (1, nil): times = "+"
        case (_, nil): times = "{\(least),}"
        case (_, let most?): times = most == least ? "{\(least)}" : "{\(least),\(most)}"
        }
        let isOne: Bool =
            switch part {
            case .one, .group: start.isEmpty
            default: false
            }
        return (isOne ? written : "(?:\(start)\(written))") + times + (isLazy ? "?" : "")
    }
}
