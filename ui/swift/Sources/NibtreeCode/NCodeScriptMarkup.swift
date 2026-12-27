// Tags in a script (JSX). The lexer reads them: for the parser an element is a template, whose pieces are its tags and
// text, and whose `${` are the braces with code in them.

extension NCodeScriptLexer {
    /// An element that is being read, with the ones in it.
    struct Markup {
        enum Part {
            case text, opening, closing
        }

        var depth = 0
        var part = Part.text
    }

    /// Whether the `<` at hand starts an element. `<T,>` and `<T extends` start a generic function, as on the web.
    var startsMarkup: Bool {
        guard hasTags, startsOperand, !definesType else {
            return false
        }
        let name = skipSpace(from: spot + 1)
        if sheet.unit(name) == UInt16(ascii: ">"), name < end {
            return true
        }
        guard name < end, isNameStart(sheet.unit(name)) else {
            return false
        }
        let after = skipSpace(from: nameEnd(name))
        let isExtended = sheet.has("extends", at: after, before: end) && !isNameStart(sheet.unit(after + 7))
        return sheet.unit(after) != UInt16(ascii: ",") && !isExtended
    }

    /// Right after `type Name =`, where a `<` starts the type of a function.
    private var definesType: Bool {
        tokens.count >= 3 && tokens[tokens.count - 1].text == "=" && tokens[tokens.count - 3].text == "type"
    }

    /// Reads on in an element, up to its end or to the next brace, which gets a token of its own.
    mutating func markup(_ open: Markup) {
        var markup = open
        var place = spot
        while place < end {
            let unit = sheet.unit(place)
            if unit == UInt16(ascii: "{") {
                addBrace(at: place, in: markup)
                return
            }
            if markup.part != .text {
                place = tagPiece(at: place, &markup)
                if markup.depth <= 0 {
                    break
                }
            } else if unit == UInt16(ascii: "<") {
                let closes = sheet.unit(place + 1) == UInt16(ascii: "/")
                markup.part = closes ? .closing : .opening
                markup.depth += closes ? 0 : 1
                place = elementName(from: place + (closes ? 2 : 1))
            } else {
                place += 1
            }
        }
        if place > spot {
            add(.template, to: place)
        }
    }

    private mutating func addBrace(at place: Int, in markup: Markup) {
        if place > spot {
            add(.template, to: place)
        }
        tokens.append(NCodeToken(kind: .sign, text: "${", range: place..<place + 1, afterNewline: false))
        spot = place + 1
        braces.append(.markup(markup))
    }

    /// Colors one name, value or sign of a tag, and says where the next one starts.
    private func tagPiece(at place: Int, _ markup: inout Markup) -> Int {
        let unit = sheet.unit(place)
        let next = place + 1 < end ? sheet.unit(place + 1) : 0
        switch unit {
        case UInt16(ascii: ">"):
            markup.depth -= markup.part == .closing ? 1 : 0
            markup.part = .text
            return place + 1
        case UInt16(ascii: "/") where next == UInt16(ascii: ">"):
            markup.depth -= 1
            markup.part = .text
            return place + 2
        case UInt16(ascii: "/") where next == unit || next == UInt16(ascii: "*"):
            let stop = commentEnd(from: place, line: next == unit)
            sheet.mark(place..<stop, .comment)
            return stop
        case UInt16(ascii: "\""), UInt16(ascii: "'"):
            let stop = sheet.quoteEnd(from: place, to: end, escapes: false)
            sheet.mark(place..<stop, .string)
            return stop
        case UInt16(ascii: "="):
            sheet.mark(place..<place + 1, .symbol)
            return place + 1
        default:
            guard isNameStart(unit) else {
                return place + 1
            }
            let stop = tagNameEnd(place)
            // The web gives both sides of `xlink:href` the color of a tag.
            let colon = UInt16(ascii: ":")
            let isSpaced = sheet.unit(stop) == colon || sheet.unit(place - 1) == colon
            sheet.mark(place..<stop, isSpaced ? .tag : .attribute)
            return stop
        }
    }

    /// Colors `Item.Row` after `<` or `</`.
    private func elementName(from start: Int) -> Int {
        var place = skipSpace(from: start)
        while place < end, isNameStart(sheet.unit(place)) {
            let stop = tagNameEnd(place)
            sheet.mark(place..<stop, .tag)
            let unit = sheet.unit(stop)
            guard stop < end, unit == UInt16(ascii: ".") || unit == UInt16(ascii: ":") else {
                return stop
            }
            if unit == UInt16(ascii: ".") {
                sheet.mark(stop..<stop + 1, .symbol)
            }
            place = stop + 1
        }
        return place
    }

    private func tagNameEnd(_ start: Int) -> Int {
        sheet.skip(from: start, to: end) { isNameStart($0) || $0.isDigit || $0 == UInt16(ascii: "-") }
    }

    private func skipSpace(from start: Int) -> Int {
        sheet.skip(from: start, to: end) { $0.isSpace }
    }
}
