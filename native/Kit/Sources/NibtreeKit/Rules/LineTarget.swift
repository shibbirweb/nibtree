/// What Go to Line reads: "42", or "42:7" with a column (`parseLineTarget` in `src/lib/editor/textCommands.ts`). Both
/// count from 1.
struct LineTarget: Hashable, Sendable {
    let line: Int
    let column: Int

    /// Nil for anything else. A line past the end is the last one.
    init?(_ words: String, lineCount: Int) {
        let parts = words.split(maxSplits: 1, omittingEmptySubsequences: false) { $0 == ":" || $0 == "," }
        let numbers = parts.map { part -> Int? in
            let digits = part.drop { $0.isWhitespace }
            let end = digits.lastIndex { !$0.isWhitespace }.map { digits.index(after: $0) } ?? digits.startIndex
            let number = digits[..<end]
            return number.allSatisfy { $0.isASCII && $0.isNumber } ? Int(number) : nil
        }
        guard let first = numbers[0], let second = numbers.count > 1 ? numbers[1] : 1 else {
            return nil
        }
        line = min(max(1, first), max(1, lineCount))
        column = max(1, second)
    }
}

extension PromptQuestion {
    /// Code > Go to Line, which starts with where the caret is.
    static func goToLine(from place: EditorPlace, lineCount: Int) -> PromptQuestion {
        PromptQuestion(
            title: "Go to Line", label: "Line[:column] (1-\(lineCount))", initial: "\(place.line):\(place.column)",
            confirmLabel: "Go",
            validate: { words in
                LineTarget(words, lineCount: lineCount) == nil
                    ? "Enter a line number, optionally with :column" : nil
            })
    }
}
