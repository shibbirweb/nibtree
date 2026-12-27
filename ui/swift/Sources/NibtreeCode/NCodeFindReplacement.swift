/// What is put in the place of a match (`getReplacement` of `@codemirror/search`). In a pattern `\n`, `\r`, `\t` and
/// `\\` are read first, then `$1`, `$&` and `$$`. `$<name>` means nothing there.
struct NCodeFindReplacement: Sendable {
    private enum Part {
        case words(String)
        /// 0 for the whole match.
        case group(Int)
    }

    private let parts: [Part]

    init(plain words: String) {
        parts = [.words(Self.normalized(words))]
    }

    init(pattern words: String, groupCount: Int) {
        let signs = Array(Self.unquoted(words).unicodeScalars)
        var (parts, plain, spot): ([Part], String.UnicodeScalarView, Int) = ([], .init(), 0)
        func add(_ number: Int) {
            parts += [.words(Self.normalized(String(plain))), .group(number)]
            plain = .init()
        }
        while spot < signs.count {
            guard signs[spot] == "$", spot + 1 < signs.count else {
                plain.append(signs[spot])
                spot += 1
                continue
            }
            if signs[spot + 1] == "$" {
                plain.append("$")
                spot += 2
                continue
            }
            if signs[spot + 1] == "&" {
                add(0)
                spot += 2
                continue
            }
            var end = spot + 1
            while end < signs.count, ("0"..."9").contains(signs[end]) {
                end += 1
            }
            // `$12` is group 1 and a "2" when there are fewer than 12.
            let digits = String(String.UnicodeScalarView(signs[spot + 1..<end]))
            let number = (1...max(1, digits.count)).reversed().lazy
                .map { (count: $0, group: Int(digits.prefix($0)) ?? 0) }
                .first { $0.group > 0 && $0.group <= groupCount }
            if let number {
                add(number.group)
                spot += 1 + number.count
            } else {
                plain.append(contentsOf: signs[spot..<max(end, spot + 1)])
                spot = max(end, spot + 1)
            }
        }
        parts.append(.words(Self.normalized(String(plain))))
        self.parts = parts
    }

    /// No other line end comes into a text.
    private static func normalized(_ words: String) -> String {
        guard words.utf8.contains(13) else {
            return words
        }
        var (units, last): ([UInt16], UInt16) = ([], 0)
        for unit in words.utf16 {
            if !(unit == .newline && last == 13) {
                units.append(unit == 13 ? .newline : unit)
            }
            last = unit
        }
        return String(decoding: units, as: UTF16.self)
    }

    private static func unquoted(_ words: String) -> String {
        let controls: [Unicode.Scalar: Unicode.Scalar] = ["n": "\n", "r": "\r", "t": "\t", "\\": "\\"]
        var (plain, isQuoted) = (String.UnicodeScalarView(), false)
        for sign in words.unicodeScalars {
            if isQuoted {
                isQuoted = false
                if let control = controls[sign] {
                    plain.append(control)
                } else {
                    plain.append("\\")
                    plain.append(sign)
                }
            } else if sign == "\\" {
                isQuoted = true
            } else {
                plain.append(sign)
            }
        }
        if isQuoted {
            plain.append("\\")
        }
        return String(plain)
    }

    /// A group without a text puts in nothing. The current app writes "undefined".
    func words(for match: NCodeMatch, in text: NCodeFindText) -> String {
        var words = ""
        for part in parts {
            switch part {
            case .words(let plain): words += plain
            case .group(0): words += text.string(match.range)
            case .group(let number):
                if let range = match.groups[number - 1] {
                    words += text.string(range)
                }
            }
        }
        return words
    }
}
