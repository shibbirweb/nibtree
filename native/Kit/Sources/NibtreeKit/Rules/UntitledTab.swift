import Foundation

/// A text that is in no file yet (`src/lib/stores/untitledTabs.ts`): the path of its tab, its title and the name a save
/// offers.
public enum UntitledTab {
    public static let title = "Untitled"
    static let fileName = "untitled.txt"
    /// How much of a text is looked at for its first line.
    public static let mostRead = 4096
    private static let mostTitle = 32
    private static let mostName = 48

    /// A new tab's path: "untitled:" and an id that no other window or start has. `now` is in milliseconds, `random`
    /// from 0 to 1.
    static func newPath(now: Int, random: Double) -> String {
        let suffix = String(Int(random * 1_679_616), radix: 36)
        return "untitled:" + String(now, radix: 36) + String(repeating: "0", count: max(0, 4 - suffix.count)) + suffix
    }

    static func newPath() -> String {
        newPath(now: Int(Date().timeIntervalSince1970 * 1000), random: Double.random(in: 0..<1))
    }

    /// The first line with something in it, cut to a tab's width.
    static func title(of text: String) -> String {
        let line = joined(firstLine(of: text)) { isSpace($0) }
        guard !line.isEmpty else {
            return title
        }
        guard line.utf16.count > mostTitle else {
            return line
        }
        return SettingValues.trimmed(prefix(line, mostTitle - 3)) + "..."
    }

    /// That line as a file's name, with ".txt" when it has no ending.
    public static func suggestedName(for text: String) -> String {
        let line = joined(firstLine(of: text)) { !isAllowed($0) || isSpace($0) }
        let name = trimmedDots(prefix(line, mostName))
        if name.isEmpty {
            return fileName
        }
        let scalars = name.unicodeScalars
        let ending = scalars.lastIndex(of: ".").map { scalars[scalars.index(after: $0)...] }
        let hasEnding = ending.map { !$0.isEmpty && $0.allSatisfy { isLetterOrNumber($0) } } ?? false
        return hasEnding ? name : "\(name).txt"
    }

    private static func firstLine(of text: String) -> String {
        for line in text.utf16.prefix(mostRead).split(separator: UInt16(ascii: "\n")) {
            let line = SettingValues.trimmed(String(decoding: Array(line), as: UTF16.self))
            if !line.isEmpty {
                return line
            }
        }
        return ""
    }

    /// The parts between the characters that `isGap` finds, with one space between them.
    private static func joined(_ line: String, _ isGap: (Unicode.Scalar) -> Bool) -> String {
        line.unicodeScalars.split(whereSeparator: isGap).map { String($0) }.joined(separator: " ")
    }

    /// As many whole characters as fit into a number of UTF-16 units.
    private static func prefix(_ text: String, _ most: Int) -> String {
        var (cut, count) = ("", 0)
        for character in text {
            count += character.utf16.count
            if count > most {
                break
            }
            cut.append(character)
        }
        return cut
    }

    /// A file whose name starts with a dot would be hidden.
    private static func trimmedDots(_ name: String) -> String {
        var rest = name.unicodeScalars[...]
        while let first = rest.first, first == "." || isSpace(first) {
            rest.removeFirst()
        }
        while let last = rest.last, last == "." || isSpace(last) {
            rest.removeLast()
        }
        return String(rest)
    }

    private static func isSpace(_ scalar: Unicode.Scalar) -> Bool { scalar.properties.isWhitespace }

    private static func isAllowed(_ scalar: Unicode.Scalar) -> Bool {
        isLetterOrNumber(scalar) || scalar == "." || scalar == "_" || scalar == "-"
    }

    private static func isLetterOrNumber(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter, .decimalNumber,
            .letterNumber, .otherNumber:
            true
        default: false
        }
    }
}
