/// A text with the parts of it that match what was typed. The core and `FuzzyMatch` count code points; a screen counts
/// UTF-16 units, as the ranges here do (`highlight` in `src/lib/search/fileSearchModel.ts`).
public struct MarkedText: Hashable, Sendable {
    public let text: String
    public private(set) var ranges: [Range<Int>] = []

    /// `indices` are places in a longer text, in which this one starts at `offset`.
    init(_ text: String, _ indices: [Int] = [], offset: Int = 0) {
        self.text = text
        guard !indices.isEmpty else {
            return
        }
        let matched = Set(indices)
        var unit = 0
        for (place, scalar) in text.unicodeScalars.enumerated() {
            let end = unit + UTF16.width(scalar)
            if matched.contains(offset + place) {
                if let last = ranges.last, last.upperBound == unit {
                    ranges[ranges.count - 1] = last.lowerBound..<end
                } else {
                    ranges.append(unit..<end)
                }
            }
            unit = end
        }
    }

    /// The same behind another text.
    func behind(_ start: String) -> MarkedText {
        let length = start.utf16.count
        var next = MarkedText(start + text)
        next.ranges = ranges.map { $0.lowerBound + length..<$0.upperBound + length }
        return next
    }
}
