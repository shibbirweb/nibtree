/// The words of the text near a caret (`src/lib/editor/wordCompletion.ts`): only the lines around it are read, the
/// nearest first, and the list has an end, so a long file takes no longer than a short one.
package enum NCodeNearWords {
    /// Lines read above and below the caret.
    package static let lines = 1500
    /// At most so many words.
    package static let most = 400

    /// The distinct words, without the one being typed, which starts at `ignored`.
    package static func words(
        near place: Int, in source: NCodeSource, _ language: NCodeLanguage, without ignored: Int?
    ) -> [String] {
        let (signs, middle) = (NCodeWords(language), source.line(at: place))
        var (words, seen): ([String], Set<String>) = ([], [])
        /// Takes the words of a line; true once there are enough.
        func collect(_ line: Int) -> Bool {
            guard source.starts.indices.contains(line) else {
                return false
            }
            let range = source.range(ofLine: line)
            var (word, start, spot) = (String.UnicodeScalarView(), range.lowerBound, range.lowerBound)
            func end() -> Bool {
                defer { word = String.UnicodeScalarView() }
                guard !word.isEmpty, start != ignored, seen.insert(String(word)).inserted else {
                    return false
                }
                words.append(String(word))
                return words.count >= most
            }
            for scalar in String(decoding: source.slice(range), as: UTF16.self).unicodeScalars {
                if signs.isWord(scalar) {
                    start = word.isEmpty ? spot : start
                    word.append(scalar)
                } else if end() {
                    return true
                }
                spot += scalar.value > 0xFFFF ? 2 : 1
            }
            return end()
        }
        for step in 0...lines where collect(middle + step) || (step > 0 && collect(middle - step)) {
            break
        }
        return words
    }
}
