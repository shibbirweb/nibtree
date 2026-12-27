/// Numbers and counts in words, in English as the whole app is (`src/lib/search/countLabel.ts`).
enum CountWords {
    enum Thing: Sendable {
        case file, `class`, symbol, match

        fileprivate var words: (one: String, more: String) {
            switch self {
            case .file: ("file", "files")
            case .class: ("class", "classes")
            case .symbol: ("symbol", "symbols")
            case .match: ("match", "matches")
            }
        }
    }

    /// "1,234".
    static func number(_ count: Int) -> String {
        let digits = String(count.magnitude)
        var text = ""
        for (index, digit) in digits.enumerated() {
            if index > 0, (digits.count - index) % 3 == 0 {
                text += ","
            }
            text.append(digit)
        }
        return (count < 0 ? "-" : "") + text
    }

    /// "1 file", "1,234 files".
    static func label(_ count: Int, _ thing: Thing) -> String {
        "\(number(count)) \(count == 1 ? thing.words.one : thing.words.more)"
    }
}
