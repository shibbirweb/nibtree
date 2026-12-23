/// Colors HTML (and Svelte, read as HTML) the way CodeMirror does on the web, with the scripts and styles inside it.
struct NCodeMarkup {
    /// Tags with no closing tag.
    private static let alone: Set<String> = [
        "area", "base", "br", "col", "command", "embed", "frame", "hr", "img", "input", "keygen", "link", "meta",
        "param", "source", "track", "wbr", "menuitem",
    ]
    /// The attributes whose value the web reads as a script: `on` and one of these.
    private static let events: Set<String> = [
        "beforeunload", "copy", "cut", "dragstart", "dragover", "dragleave", "dragenter", "dragend", "drag", "paste",
        "focus", "blur", "change", "click", "load", "mousedown", "mouseenter", "mouseleave", "mouseup", "keydown",
        "keyup", "resize", "scroll", "unload",
    ]

    private let sheet: NCodeSheet
    private let end: Int
    /// Whether a closing tag that closes nothing is an error; Markdown's scraps of HTML are not checked.
    private let matching: Bool
    private var spot: Int
    private var open: [String] = []

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>, matching: Bool) {
        var markup = NCodeMarkup(sheet: sheet, range: range, matching: matching)
        while markup.spot < markup.end {
            markup.step()
        }
    }

    private init(sheet: NCodeSheet, range: Range<Int>, matching: Bool) {
        self.sheet = sheet
        self.matching = matching
        spot = range.lowerBound
        end = range.upperBound
    }

    private static func isName(_ unit: UInt16) -> Bool {
        unit.startsName || unit.isDigit || unit == UInt16(ascii: "-") || unit == UInt16(ascii: ".")
            || unit == UInt16(ascii: ":")
    }

    private mutating func take(to stop: Int, _ ink: NCodeInk) {
        let stop = max(spot, min(stop, end))
        sheet.mark(spot..<stop, ink)
        spot = stop
    }

    /// The end of what starts at `spot` and closes with `closer`, or the end of the text.
    private func through(_ closer: String, after length: Int) -> Int {
        let inside = min(spot + length, end)..<end
        return sheet.find(closer, in: inside).map { $0 + closer.utf8.count } ?? end
    }

    private mutating func step() {
        let unit = sheet.unit(spot)
        if unit == UInt16(ascii: "&") {
            let stop = sheet.skip(from: spot + 1, to: end) {
                $0 != UInt16(ascii: ";") && $0 != UInt16(ascii: "&") && !$0.isSpace
            }
            let closed = stop > spot + 1 && stop < end && sheet.unit(stop) == UInt16(ascii: ";")
            if closed {
                take(to: stop + 1, .string)
            } else {
                spot += 1
            }
        } else if unit != UInt16(ascii: "<") {
            spot += 1
        } else if sheet.has("<!--", at: spot, before: end) {
            take(to: through("-->", after: 4), .comment)
        } else if sheet.has("<!doctype", at: spot, before: end) || sheet.has("<!DOCTYPE", at: spot, before: end) {
            take(to: through(">", after: 9), .meta)
        } else if sheet.has("<?", at: spot, before: end) {
            take(to: through("?>", after: 2), .meta)
        } else if sheet.has("</", at: spot, before: end) {
            closingTag()
        } else if spot + 1 < end, sheet.unit(spot + 1).startsName {
            openingTag()
        } else {
            spot += 1
        }
    }

    private mutating func closingTag() {
        spot += 2
        let stop = sheet.skip(from: spot, to: end, while: Self.isName)
        guard stop > spot else {
            return
        }
        let name = sheet.string(spot..<stop).lowercased()
        if let index = open.lastIndex(of: name) {
            open.removeSubrange(index...)
            take(to: stop, .type)
        } else {
            take(to: stop, matching ? .invalid : .type)
        }
        spot = min(end, sheet.skip(from: spot, to: end) { $0 != UInt16(ascii: ">") && $0 != UInt16(ascii: "<") })
    }

    private mutating func openingTag() {
        spot += 1
        let stop = sheet.skip(from: spot, to: end, while: Self.isName)
        let name = sheet.string(spot..<stop).lowercased()
        take(to: stop, .type)
        let attributes = attributes()
        if !Self.alone.contains(name) {
            open.append(name)
        }
        if name == "script" || name == "style" || name == "textarea" {
            rawText(of: name, attributes: attributes)
        }
    }

    /// The tag's attributes up to its end, by name.
    private mutating func attributes() -> [String: String] {
        var found: [String: String] = [:]
        while spot < end {
            let unit = sheet.unit(spot)
            if unit == UInt16(ascii: ">") {
                spot += 1
                return found
            }
            if unit == UInt16(ascii: "<") {
                return found
            }
            let nameStop = sheet.skip(from: spot, to: end, while: Self.isAttributeName)
            if nameStop == spot {
                spot += 1
                continue
            }
            let name = sheet.string(spot..<nameStop)
            take(to: nameStop, .property)
            let sign = sheet.skip(from: spot, to: end) { $0.isSpace }
            guard sign < end, sheet.unit(sign) == UInt16(ascii: "=") else {
                continue
            }
            spot = sign
            take(to: sign + 1, .symbol)
            spot = sheet.skip(from: spot, to: end) { $0.isSpace }
            found[name] = attributeValue(of: name)
        }
        return found
    }

    private static func isAttributeName(_ unit: UInt16) -> Bool {
        unit > 32 && !(0x7F...0x9F).contains(unit) && ![34, 39, 60, 61, 62, 47].contains(unit)
    }

    /// Colors the value at hand and returns it without its quotes. The value of an event is a script, and `style`'s
    /// is CSS.
    private mutating func attributeValue(of name: String) -> String {
        let start = spot
        let unit = sheet.unit(spot)
        let quoted = unit == UInt16(ascii: "\"") || unit == UInt16(ascii: "'")
        let stop: Int
        let inside: Range<Int>
        if quoted {
            stop = sheet.quoteEnd(from: spot, to: end, escapes: false)
            let closed = stop > start + 1 && sheet.unit(stop - 1) == unit
            inside = min(start + 1, stop)..<max(min(start + 1, stop), closed ? stop - 1 : stop)
        } else {
            // Up to a space, a quote, a backtick, `=`, `<` or `>`.
            stop = sheet.skip(from: spot, to: end) { !$0.isSpace && ![34, 39, 96, 60, 61, 62].contains($0) }
            inside = start..<stop
        }
        take(to: stop, .string)
        let event = name.hasPrefix("on") && Self.events.contains(String(name.dropFirst(2)))
        if event || name == "style" {
            sheet.mark(inside, .plain)
            if event {
                NCodeScript.paint(sheet, inside, typed: false)
            } else {
                NCodeStyles.paint(sheet, inside, declarations: true)
            }
        }
        return sheet.string(inside)
    }

    /// The text of a script, a style or a text area, up to its closing tag.
    private mutating func rawText(of name: String, attributes: [String: String]) {
        let inside = spot..<(sheet.find("</" + name, in: spot..<end) ?? end)
        spot = inside.upperBound
        let type = attributes["type"] ?? ""
        let lang = attributes["lang"] ?? ""
        if name == "script" {
            let typed = type == "text/typescript" || lang == "ts"
            if typed || type.isEmpty || type == "module" || type.hasSuffix("script") || type.hasSuffix("json") {
                NCodeScript.paint(sheet, inside, typed: typed)
            }
        } else if name == "style", lang.isEmpty || lang == "css", type.isEmpty || type.hasSuffix("css") {
            NCodeStyles.paint(sheet, inside)
        }
    }
}
