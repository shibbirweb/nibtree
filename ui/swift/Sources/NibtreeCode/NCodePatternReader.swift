/// Reads a JavaScript pattern as `new RegExp(pattern, "u")` does, which is strict: a sign that means nothing is a
/// mistake. What only newer engines know (`(?i:`, two groups of one name) is refused with its reason.
struct NCodePatternReader {
    private static let deepest = 100

    let pattern: [UInt32]
    let ignoresCase: Bool
    var spot = 0
    private var depth = 0
    private var groupCount = 0
    private var names: [String: Int] = [:]
    /// Groups that are asked for by number, before all of them are known.
    var asked: [Int] = []
    var askedNames: [String] = []

    /// The pattern, how many groups it has, and their names.
    static func read(
        _ pattern: String, ignoresCase: Bool
    ) throws -> (node: NCodeFindNode, groupCount: Int, names: [String: Int]) {
        var reader = NCodePatternReader(pattern, ignoresCase: ignoresCase)
        let node = try reader.choice()
        if reader.spot < reader.pattern.count {
            throw NCodeFindProblem("There is a ) without its (")
        }
        if let missing = reader.asked.first(where: { $0 > reader.groupCount }) {
            throw NCodeFindProblem("There is no group \(missing)")
        }
        if let missing = reader.askedNames.first(where: { reader.names[$0] == nil }) {
            throw NCodeFindProblem("There is no group <\(missing)>")
        }
        return (node, reader.groupCount, reader.names)
    }

    private init(_ pattern: String, ignoresCase: Bool) {
        self.pattern = pattern.unicodeScalars.map(\.value)
        self.ignoresCase = ignoresCase
    }

    // MARK: Signs

    var next: UInt32? { spot < pattern.count ? pattern[spot] : nil }

    static func value(_ sign: Unicode.Scalar) -> UInt32 { sign.value }

    mutating func take(_ words: String) -> Bool {
        let wanted = words.unicodeScalars.map(\.value)
        guard spot + wanted.count <= pattern.count, pattern[spot..<spot + wanted.count].elementsEqual(wanted) else {
            return false
        }
        spot += wanted.count
        return true
    }

    static func words(_ characters: some Sequence<UInt32>) -> String {
        var words = String.UnicodeScalarView()
        words.append(contentsOf: characters.map { Unicode.Scalar($0) ?? "\u{FFFD}" })
        return String(words)
    }

    // MARK: Parts

    private mutating func choice() throws -> NCodeFindNode {
        depth += 1
        defer { depth -= 1 }
        guard depth <= Self.deepest else {
            throw NCodeFindProblem("Too many groups in each other")
        }
        var ways = [try sequence()]
        while take("|") {
            ways.append(try sequence())
        }
        return ways.count == 1 ? ways[0] : .choice(ways)
    }

    private mutating func sequence() throws -> NCodeFindNode {
        var parts: [NCodeFindNode] = []
        while let sign = next, sign != Self.value("|"), sign != Self.value(")") {
            let (part, canRepeat) = try part()
            parts.append(try repeated(part, canRepeat))
        }
        return parts.count == 1 ? parts[0] : .sequence(parts)
    }

    private mutating func part() throws -> (NCodeFindNode, canRepeat: Bool) {
        if take("^") {
            return (.lineStart, false)
        }
        if take("$") {
            return (.lineEnd, false)
        }
        if take(".") {
            return (.one("[^\(NCodeFindSets.ends)]"), true)
        }
        if take("(") {
            return try group()
        }
        if take("[") {
            return (.one(try set()), true)
        }
        if take("\\") {
            return try escape()
        }
        guard let sign = next else {
            return (.sequence([]), false)
        }
        spot += 1
        switch sign {
        case Self.value("*"), Self.value("+"), Self.value("?"):
            throw NCodeFindProblem("Nothing to repeat before \(Self.words([sign]))")
        case Self.value("]"), Self.value("{"), Self.value("}"):
            throw NCodeFindProblem("Write \\\(Self.words([sign])) to find this bracket")
        default: return (.one(NCodeFindSets.one(sign, ignoresCase: ignoresCase)), true)
        }
    }

    private mutating func repeated(_ part: NCodeFindNode, _ canRepeat: Bool) throws -> NCodeFindNode {
        let times: (least: Int, most: Int?)
        if take("*") {
            times = (0, nil)
        } else if take("+") {
            times = (1, nil)
        } else if take("?") {
            times = (0, 1)
        } else if take("{") {
            guard let first = number() else {
                throw NCodeFindProblem("Write \\{ to find this bracket")
            }
            times = (first, take(",") ? number() : first)
            guard take("}") else {
                throw NCodeFindProblem("A number of times needs its }")
            }
            if let most = times.most, most < times.least {
                throw NCodeFindProblem("{\(times.least),\(most)} has its numbers the wrong way round")
            }
        } else {
            return part
        }
        guard canRepeat else {
            throw NCodeFindProblem("Nothing to repeat")
        }
        return .loop(part, least: times.least, most: times.most, isLazy: take("?"))
    }

    mutating func number() -> Int? {
        let start = spot
        while let sign = next, sign >= 0x30, sign <= 0x39 {
            spot += 1
        }
        return spot == start ? nil : Int(Self.words(pattern[start..<spot])) ?? Int(Int32.max)
    }

    private mutating func group() throws -> (NCodeFindNode, canRepeat: Bool) {
        let looks: [(String, isAhead: Bool, isNegative: Bool)] = [
            ("?=", true, false), ("?!", true, true), ("?<=", false, false), ("?<!", false, true),
        ]
        for look in looks where take(look.0) {
            let part = try inside()
            return (.look(part, isAhead: look.isAhead, isNegative: look.isNegative), false)
        }
        if take("?:") {
            return (.group(try inside(), number: nil), true)
        }
        var name: String?
        if take("?<") {
            name = try self.name()
        } else if next == Self.value("?") {
            throw NCodeFindProblem("Groups that begin with (? and this sign are not supported")
        }
        groupCount += 1
        let number = groupCount
        if let name, names.updateValue(number, forKey: name) != nil {
            throw NCodeFindProblem("Two groups are called <\(name)>")
        }
        return (.group(try inside(), number: number), true)
    }

    private mutating func inside() throws -> NCodeFindNode {
        let part = try choice()
        guard take(")") else {
            throw NCodeFindProblem("A group needs its )")
        }
        return part
    }

    /// Up to its `>`.
    mutating func name() throws -> String {
        var name = String.UnicodeScalarView()
        while let sign = next, sign != Self.value(">") {
            spot += 1
            guard let scalar = Unicode.Scalar(sign),
                scalar == "$" || scalar == "_" || scalar.properties.isIDStart
                    || (!name.isEmpty && scalar.properties.isIDContinue)
            else {
                throw NCodeFindProblem("The name of a group has only letters, digits, $ and _")
            }
            name.append(scalar)
        }
        guard take(">"), !name.isEmpty else {
            throw NCodeFindProblem("The name of a group stands in < and >")
        }
        return String(name)
    }
}
