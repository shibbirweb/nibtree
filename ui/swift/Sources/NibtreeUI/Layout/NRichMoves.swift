import AppKit

/// Where the arrow keys go from a place, by character and by word. They step over a whole piece of HTML.
extension NRichDraft {
    enum Step {
        case character, word
    }

    func next(_ spot: NRichSpot, by step: Step) -> NRichSpot {
        let text = document.blocks[spot.block].text
        guard spot.offset < text.length else {
            return spot.block + 1 < document.blocks.count ? NRichSpot(block: spot.block + 1, offset: 0) : spot
        }
        let words = String(decoding: text.units, as: UTF16.self)
        var end: Int
        switch step {
        case .character:
            end = NSMaxRange((words as NSString).rangeOfComposedCharacterSequence(at: spot.offset))
        case .word:
            end = NSAttributedString(string: words).nextWord(from: spot.offset, forward: true)
        }
        end = max(end, spot.offset + 1)
        return NRichSpot(block: spot.block, offset: text.rawRange(around: end)?.upperBound ?? min(end, text.length))
    }

    func previous(_ spot: NRichSpot, by step: Step) -> NRichSpot {
        let text = document.blocks[spot.block].text
        guard spot.offset > 0 else {
            return spot.block > 0 ? clamped(NRichSpot(block: spot.block - 1, offset: .max)) : spot
        }
        let words = String(decoding: text.units, as: UTF16.self)
        var start: Int
        switch step {
        case .character:
            start = (words as NSString).rangeOfComposedCharacterSequence(at: spot.offset - 1).location
        case .word:
            start = NSAttributedString(string: words).nextWord(from: spot.offset, forward: false)
        }
        start = min(max(0, start), spot.offset - 1)
        return NRichSpot(block: spot.block, offset: text.rawRange(around: start)?.lowerBound ?? start)
    }

    /// The word around `spot`, as a double click selects it.
    func word(at spot: NRichSpot) -> NRichSelection {
        let text = document.blocks[spot.block].text
        guard text.length > 0 else {
            return NRichSelection(spot)
        }
        let words = NSAttributedString(string: String(decoding: text.units, as: UTF16.self))
        let range = words.doubleClick(at: min(spot.offset, text.length - 1))
        return NRichSelection(
            anchor: NRichSpot(block: spot.block, offset: range.location),
            head: NRichSpot(block: spot.block, offset: NSMaxRange(range)))
    }

    /// All the words of a block, as a triple click selects them.
    func whole(_ block: Int) -> NRichSelection {
        NRichSelection(
            anchor: NRichSpot(block: block, offset: 0), head: clamped(NRichSpot(block: block, offset: .max)))
    }

    var all: NRichSelection {
        NRichSelection(
            anchor: NRichSpot(block: 0, offset: 0),
            head: clamped(NRichSpot(block: document.blocks.count - 1, offset: .max)))
    }

    /// `spot`, moved out of a piece of HTML.
    func settled(_ spot: NRichSpot) -> NRichSpot {
        let spot = clamped(spot)
        guard let range = document.blocks[spot.block].text.rawRange(around: spot.offset) else {
            return spot
        }
        let isNearEnd = spot.offset - range.lowerBound > range.upperBound - spot.offset
        return NRichSpot(block: spot.block, offset: isNearEnd ? range.upperBound : range.lowerBound)
    }

    // MARK: One string, for macOS

    /// The place's index in all the words, with a newline after each block.
    func index(_ spot: NRichSpot) -> Int {
        document.blocks[..<spot.block].reduce(0) { $0 + $1.text.length + 1 } + spot.offset
    }

    func spot(_ index: Int) -> NRichSpot {
        var rest = max(0, index)
        for (number, block) in document.blocks.enumerated() {
            let length = block.text.length
            if rest <= length {
                return NRichSpot(block: number, offset: rest)
            }
            rest -= length + 1
        }
        return all.head
    }

    var words: String {
        document.blocks.map { String(decoding: $0.text.units, as: UTF16.self) }.joined(separator: "\n")
    }
}
