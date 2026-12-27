import Foundation

/// The list: which words go with what was typed, the best first (`sortOptions` of `@codemirror/autocomplete`).
package enum NCodeOffers {
    /// `text` gives the units of a range of the text as it is now.
    package static func rows(
        _ groups: [NCodeOfferGroup], to caret: Int, text: (Range<Int>) -> [UInt16]
    ) -> [NCodeOfferRow] {
        var rows: [NCodeOfferRow] = []
        for group in groups where group.start <= caret {
            var matcher = NCodeOfferMatcher(text(group.start..<caret))
            for offer in group.offers {
                if let (score, matches) = matcher.match(Array(offer.label.utf16)) {
                    rows.append(
                        NCodeOfferRow(offer: offer, start: group.start, matches: matches, score: score + offer.boost))
                }
            }
        }
        // Many have the same score, so each is only taken apart once.
        let keys = rows.map { NCodeOfferName($0.offer.label) }
        let order = rows.indices.sorted { one, other in
            if rows[one].score != rows[other].score {
                return rows[one].score > rows[other].score
            }
            return keys[one] == keys[other] ? one < other : keys[one] < keys[other]
        }
        return single(order.map { rows[$0] })
    }

    /// Of a word that several sources have, the one that says most.
    private static func single(_ rows: [NCodeOfferRow]) -> [NCodeOfferRow] {
        var (kept, last): ([NCodeOfferRow], NCodeOffer?) = ([], nil)
        for row in rows {
            let offer = row.offer
            if let last, last.label == offer.label, last.apply == offer.apply, last.boost == offer.boost,
                last.kind == nil || offer.kind == nil || last.kind == offer.kind
            {
                if offer.worth > last.worth {
                    kept[kept.count - 1] = row
                }
            } else {
                kept.append(row)
            }
            last = offer
        }
        return kept
    }
}

/// A word in the order of a dictionary, as `localeCompare` has it: signs, digits, letters; then accents; then small
/// letters before capital ones.
struct NCodeOfferName: Comparable {
    private static let signs = Array("_-,;:!?.'\"()[]{}@*/\\&#%`^+<=>|~$".unicodeScalars.map(\.value))
    private static let ranks: [UInt32] = (UInt32(0)..<128).map { point in
        switch point {
        case 48...57: point + 100
        case 65...90: point + 132
        case 97...122: point + 100
        default: signs.firstIndex(of: point).map { UInt32($0) + 10 } ?? 1
        }
    }

    private var letters: [UInt32] = []
    private var accents: [UInt32] = []
    private var capitals: [UInt32] = []

    init(_ word: String) {
        let isPlain = word.utf8.allSatisfy { $0 < 128 }
        for scalar in (isPlain ? word : word.decomposedStringWithCanonicalMapping).unicodeScalars {
            if scalar.value < 128 {
                letters.append(Self.ranks[Int(scalar.value)])
                accents.append(0)
                capitals.append(scalar.value >= 65 && scalar.value <= 90 ? 1 : 0)
            } else if scalar.properties.generalCategory == .nonspacingMark, !accents.isEmpty {
                accents[accents.count - 1] = scalar.value
            } else {
                let small = scalar.properties.lowercaseMapping
                letters.append((small.unicodeScalars.first?.value ?? scalar.value) + 1000)
                accents.append(0)
                capitals.append(small == String(scalar) ? 0 : 1)
            }
        }
    }

    static func < (one: NCodeOfferName, other: NCodeOfferName) -> Bool {
        if one.letters != other.letters {
            return one.letters.lexicographicallyPrecedes(other.letters)
        }
        if one.accents != other.accents {
            return one.accents.lexicographicallyPrecedes(other.accents)
        }
        return one.capitals.lexicographicallyPrecedes(other.capitals)
    }
}
