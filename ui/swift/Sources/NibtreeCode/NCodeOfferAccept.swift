extension NCodeSource {
    /// Puts a word of the list in at the main caret, and at each other one that has the same letters before it
    /// (`insertCompletionText` of `@codemirror/autocomplete`). A line may take its right indentation with it, as after
    /// a typed letter.
    package func accepted(
        _ row: NCodeOfferRow, at carets: NCodeCarets, in language: NCodeLanguage, indent: NCodeIndent, indents: Bool
    ) -> NCodeEdit? {
        let (words, main) = (row.offer.apply ?? row.offer.label, carets.main.range)
        let back = main.lowerBound - row.start
        guard back >= 0 else {
            return nil
        }
        let typed = slice(row.start..<main.lowerBound)
        let own = row.start..<main.upperBound
        var end = 0
        let strokes = carets.all.enumerated().map { index, caret -> NCodeStroke in
            let range = max(0, caret.range.lowerBound - back)..<caret.range.upperBound
            let isMain = index == carets.mainIndex
            // Two carets close to each other may want the same letters: the main one gets them.
            let isFree = range.lowerBound >= end
                && (range.upperBound <= own.lowerBound || range.lowerBound >= own.upperBound)
            let isSame = caret.range.lowerBound >= back
                && slice(range.lowerBound..<caret.range.lowerBound) == typed
            guard isMain || (isFree && isSame) else {
                return NCodeStroke([], caret: caret)
            }
            end = range.upperBound
            return NCodeStroke(words, over: range)
        }
        let outdent = NCodeOutdent(
            source: self, language: language.inside(self, at: carets.main.head), indent: indent)
        let indented = indents ? outdent.indented(strokes, words, at: carets, back: back) : nil
        return NCodeTyped(indented ?? strokes, main: carets.mainIndex).edit
    }
}
