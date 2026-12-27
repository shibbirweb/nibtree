/// What stands behind a `\` or in `[ ]`.
extension NCodePatternReader {
    private static let signs = Set("^$\\.*+?()[]{}|/".unicodeScalars.map(\.value))

    // MARK: Escapes

    mutating func escape() throws -> (NCodeFindNode, canRepeat: Bool) {
        if take("b") {
            return (.boundary(isOne: true), false)
        }
        if take("B") {
            return (.boundary(isOne: false), false)
        }
        if take("k") {
            guard take("<") else {
                throw NCodeFindProblem("\\k needs the name of a group: \\k<name>")
            }
            let name = try name()
            askedNames.append(name)
            return (.backToName(name), true)
        }
        if let sign = next, sign >= 0x31, sign <= 0x39, let number = number() {
            asked.append(number)
            return (.back(number), true)
        }
        if let set = try classEscape() {
            return (.one("[\(set)]"), true)
        }
        return (.one(NCodeFindSets.one(try character(inSet: false), ignoresCase: ignoresCase)), true)
    }

    /// `\d` and others, as a part of a set; nil for one character.
    private mutating func classEscape() throws -> String? {
        let sets: [(String, String)] = [
            ("d", NCodeFindSets.digits), ("w", NCodeFindSets.words), ("s", NCodeFindSets.spaces),
        ]
        for (letter, set) in sets {
            if take(letter) {
                return set
            }
            if take(letter.uppercased()) {
                return "[^\(set)]"
            }
        }
        let isNot = next == Self.value("P")
        guard isNot || next == Self.value("p") else {
            return nil
        }
        spot += 1
        guard take("{"), let end = pattern[spot...].firstIndex(of: Self.value("}")) else {
            throw NCodeFindProblem("\\p needs a property: \\p{L}")
        }
        let property = Self.words(pattern[spot..<end])
        spot = end + 1
        guard Self.isKnown(property) else {
            throw NCodeFindProblem("There is no property \(property)")
        }
        return "\\\(isNot ? "P" : "p"){\(property)}"
    }

    private static func isKnown(_ property: String) -> Bool {
        let parts = property.split(separator: "=", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2 else {
            return NCodeFindSets.categories.contains(property) || NCodeFindSets.properties.contains(property)
        }
        switch parts[0] {
        case "General_Category", "gc": return NCodeFindSets.categories.contains(parts[1])
        // macOS says so when it does not know the script.
        case "Script", "sc", "Script_Extensions", "scx":
            return !parts[1].isEmpty && parts[1].utf16.allSatisfy { $0.isLetter || $0 == .underscore }
        default: return false
        }
    }

    private mutating func character(inSet: Bool) throws -> UInt32 {
        guard let sign = next else {
            throw NCodeFindProblem("A \\ at the end finds nothing")
        }
        spot += 1
        let controls: [Unicode.Scalar: UInt32] = ["f": 0xC, "n": 0xA, "r": 0xD, "t": 0x9, "v": 0xB]
        if let control = Unicode.Scalar(sign).flatMap({ controls[$0] }) {
            return control
        }
        switch sign {
        case Self.value("0") where !(next.map { $0 >= 0x30 && $0 <= 0x39 } ?? false): return 0
        case Self.value("b") where inSet: return 8
        case Self.value("-") where inSet: return sign
        case Self.value("c"):
            if let letter = next, letter < 0x80, UInt16(letter).isLetter {
                spot += 1
                return letter & 0x1F
            }
        case Self.value("x"):
            if let value = hex(2) {
                return value
            }
        case Self.value("u"):
            if let value = try unicode() {
                return value
            }
        default:
            if Self.signs.contains(sign) {
                return sign
            }
        }
        throw NCodeFindProblem("\\\(Self.words([sign])) means nothing in a pattern")
    }

    private mutating func hex(_ count: Int) -> UInt32? {
        guard spot + count <= pattern.count, let value = Self.hex(pattern[spot..<spot + count]) else {
            return nil
        }
        spot += count
        return value
    }

    private static func hex(_ digits: ArraySlice<UInt32>) -> UInt32? {
        let words = words(digits)
        return words.utf8.allSatisfy { $0 != 0x2B && $0 != 0x2D } ? UInt32(words, radix: 16) : nil
    }

    /// Behind `\u`: four digits, two halves of a character, or any number in braces.
    private mutating func unicode() throws -> UInt32? {
        if take("{") {
            guard let end = pattern[spot...].firstIndex(of: Self.value("}")),
                let value = Self.hex(pattern[spot..<end]), value <= 0x10FFFF
            else {
                throw NCodeFindProblem("\\u{ needs the number of a character and its }")
            }
            spot = end + 1
            return value
        }
        guard let value = hex(4) else {
            return nil
        }
        let start = spot
        if value >= 0xD800, value < 0xDC00, take("\\u"), let low = hex(4), low >= 0xDC00, low < 0xE000 {
            return 0x10000 + (value - 0xD800) << 10 + (low - 0xDC00)
        }
        spot = start
        return value
    }

    // MARK: Sets

    /// Behind its `[`.
    mutating func set() throws -> String {
        let isNot = take("^")
        var parts = ""
        while !take("]") {
            guard next != nil else {
                throw NCodeFindProblem("A set needs its ]")
            }
            let first = try setPart()
            guard spot + 1 < pattern.count, pattern[spot] == Self.value("-"), pattern[spot + 1] != Self.value("]")
            else {
                parts += first.written
                continue
            }
            spot += 1
            guard let from = first.character, let to = try setPart().character else {
                throw NCodeFindProblem("A range in a set goes from one character to another")
            }
            guard from <= to else {
                throw NCodeFindProblem("A range in a set has its ends the wrong way round")
            }
            parts += "\(NCodeFindSets.written(from))-\(NCodeFindSets.written(to))"
        }
        if parts.isEmpty {
            return isNot ? NCodeFindSets.all : NCodeFindSets.none
        }
        return "[\(isNot ? "^" : "")\(parts)]"
    }

    private mutating func setPart() throws -> (written: String, character: UInt32?) {
        let character: UInt32
        if take("\\") {
            if let set = try classEscape() {
                return (set, nil)
            }
            character = try self.character(inSet: true)
        } else {
            character = pattern[spot]
            spot += 1
        }
        return (NCodeFindSets.written(character), character)
    }
}
