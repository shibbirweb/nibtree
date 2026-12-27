import Foundation
import NibtreeCode
import Testing

/// A sample of code, and the inks that the current app gives it, written by `bun run ui:swift:inks`.
struct Sample: Sendable, CustomTestStringConvertible {
    let ending: String
    let language: NCodeLanguage
    /// The lines of broken code that the web's parser repairs in a way of its own.
    var known: Set<Int> = []
    /// The lines where a bracket has another color than on the web, for its parser has a name of its own for one side
    /// (`#[` in Rust and PHP, `{$`, a comment in braces), or reads less of the line (`#define`, a script that is a
    /// template) or none of it as code (`${{` in YAML).
    var knownBrackets: Set<Int> = []

    /// The lines whose arrow hides something else than on the web, or that have one here only: names in `match`,
    /// `- ` and `? ` and the text below `|` of YAML, broken code, tags around PHP, `=>` in a
    /// tag of Svelte, which the web reads as its end.
    var knownFolds: Set<Int> = []

    var testDescription: String { ending }

    static let all = [
        Sample(ending: "ts", language: .ts), Sample(ending: "js", language: .js),
        Sample(ending: "html", language: .html, knownBrackets: [14]),
        Sample(ending: "svelte", language: .svelte, knownFolds: [11]),
        Sample(ending: "css", language: .css, knownFolds: [17]),
        Sample(ending: "json", language: .json), Sample(ending: "md", language: .md),
        Sample(ending: "py", language: .python, knownFolds: [32]),
        Sample(ending: "rs", language: .rust, known: [31], knownBrackets: [1], knownFolds: [30]),
        Sample(ending: "php", language: .php, knownBrackets: [15, 65], knownFolds: [2, 4, 83]),
        Sample(ending: "yaml", language: .yaml, knownBrackets: [24], knownFolds: [20, 29, 30, 35, 37, 39, 50]),
        Sample(ending: "sql", language: .sql), Sample(ending: "go", language: .go),
        Sample(ending: "java", language: .java, known: [90, 94]),
        Sample(ending: "xml", language: .xml, knownFolds: [14]),
        Sample(ending: "cpp", language: .cpp, known: [108], knownBrackets: [5]),
        Sample(ending: "kt", language: .kotlin), Sample(ending: "cs", language: .csharp),
        Sample(ending: "swift", language: .swift), Sample(ending: "rb", language: .ruby),
        Sample(ending: "sh", language: .shell), Sample(ending: "toml", language: .toml),
        Sample(ending: "dockerfile", language: .dockerfile),
        Sample(ending: "tsx", language: .tsx, knownBrackets: [16, 17, 19]), Sample(ending: "jsx", language: .js),
    ]

    struct Inks: Decodable {
        let inks: [String]
        let styles: [String]?
    }

    private static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("Samples")

    func source() throws -> String {
        try String(contentsOf: Self.folder.appendingPathComponent("sample.\(ending)"), encoding: .utf8)
    }

    /// The code before its first mistake, to repeat for a long file.
    func soundSource() throws -> String {
        let lines = try source().components(separatedBy: "\n")
        let sound = lines.prefix { line in
            !["never", "broken", "wrong", "@bad", "bad:"].contains { line.lowercased().contains($0) }
        }
        return sound.joined(separator: "\n") + "\n"
    }

    func webInks() throws -> Inks {
        let file = Self.folder.appendingPathComponent("sample.\(ending).inks.json")
        return try JSONDecoder().decode(Inks.self, from: Data(contentsOf: file))
    }

    /// 1 to 3 for the color of each bracket, `x` for one that nothing opened.
    func webBrackets() throws -> [String] {
        let file = Self.folder.appendingPathComponent("sample.\(ending).brackets.inks.json")
        return try JSONDecoder().decode([String].self, from: Data(contentsOf: file))
    }

    /// What each arrow hides: `6:46 10:0` from line 6 behind 46 units to line 10.
    func webFolds() throws -> [String] {
        let file = Self.folder.appendingPathComponent("sample.\(ending).folds.inks.json")
        return try JSONDecoder().decode([String].self, from: Data(contentsOf: file))
    }

    /// The lines that differ from the web, with both colors under them. A space has no color to see unless it is
    /// underlined.
    func differences() throws -> [(line: Int, text: String)] {
        let lines = try source().components(separatedBy: "\n")
        let web = try webInks()
        let inks = NCodeHighlight.inks(try source(), of: language)
        var found: [(line: Int, text: String)] = []
        var start = 0
        for (number, line) in lines.enumerated() {
            let units = Array(line.utf16)
            let own = inks[start..<start + units.count]
            start += units.count + 1
            let letters = Self.padded(web.inks[number], to: units.count)
            let styles = Self.padded(web.styles?[number] ?? "", to: units.count)
            let isSame = zip(units.indices, own).allSatisfy { index, ink in
                let style = web.styles == nil && letters[index] == "m" ? "2" : styles[index]
                if units[index] == 32 || units[index] == 9 {
                    return ink.underline == "4567".contains(style)
                }
                return ink.letter == letters[index] && ink.style == style
            }
            if !isSame {
                let ours = String(own.map(\.letter))
                let text = "\(ending):\(number + 1)\n  code \(line)\n  web  \(String(letters))\n  here \(ours)"
                found.append((number + 1, text))
            }
        }
        return found
    }

    private static func padded(_ marks: String, to count: Int) -> [Character] {
        let marks = Array(marks)
        return marks + Array(repeating: " ", count: max(0, count - marks.count))
    }
}

extension NCodeInk {
    /// Its letter in the files of `code-inks.ts`.
    var letter: Character {
        switch tone {
        case .plain: " "
        case .keyword: "k"
        case .constant: "c"
        case .symbol: "o"
        case .string: "s"
        case .number: "n"
        case .comment: "m"
        case .type: "t"
        case .function: "f"
        case .property: "p"
        case .meta: "a"
        case .invalid: "i"
        case .tag: "g"
        case .attribute: "r"
        }
    }

    var style: Character {
        let sum = (bold ? 1 : 0) + (italic ? 2 : 0) + (underline ? 4 : 0)
        return sum == 0 ? " " : Character(String(sum))
    }
}
