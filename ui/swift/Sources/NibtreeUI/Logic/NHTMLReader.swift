/// One element of a rendered page, or the text between them.
indirect enum NHTMLNode: Equatable, Sendable {
    case text(String)
    case element(NHTMLElement)
}

struct NHTMLElement: Equatable, Sendable {
    let tag: String
    var attributes: [String: String] = [:]
    var children: [NHTMLNode] = []

    func has(_ name: String) -> Bool {
        attributes["class"]?.split(separator: " ").contains { $0 == name } ?? false
    }
}

/// Reads HTML into elements, forgiving like a browser, and cleans it as the web's DOMPurify does: scripts, frames and
/// their text are dropped, an address that runs code is removed, and a tag it does not know keeps its words.
struct NHTMLReader {
    /// Elements that go with everything in them.
    private static let dropped: Set<String> = [
        "script", "style", "iframe", "noscript", "title", "textarea", "template", "svg", "math", "object", "embed",
        "audio", "video", "canvas", "select", "noembed", "noframes", "head", "xmp",
    ]
    private static let bare: Set<String> = ["br", "hr", "img", "input", "wbr", "col", "source", "meta", "link", "base"]
    /// What ends an open paragraph.
    private static let blocks: Set<String> = [
        "address", "article", "aside", "blockquote", "center", "details", "div", "dl", "fieldset", "figcaption",
        "figure", "footer", "form", "h1", "h2", "h3", "h4", "h5", "h6", "header", "hr", "main", "menu", "nav", "ol",
        "p", "pre", "section", "summary", "table", "ul",
    ]
    private static let cells: Set<String> = ["td", "th"]
    private static let sections: Set<String> = ["thead", "tbody", "tfoot"]

    private let units: [UInt16]
    /// A preview's rules, in `strict(_:)`.
    private let isStrict: Bool
    private var spot = 0
    /// The open elements; the first is the page.
    private var open = [NHTMLElement(tag: "")]

    static func read(_ html: String, strict: Bool = false) -> [NHTMLNode] {
        var reader = NHTMLReader(units: Array(html.utf16), isStrict: strict)
        reader.run()
        return reader.open[0].children
    }

    private init(units: [UInt16], isStrict: Bool) {
        self.units = units
        self.isStrict = isStrict
    }

    private mutating func run() {
        while spot < units.count {
            let next = units[spot...].firstIndex(of: NMarkdownUnit.less) ?? units.count
            if next > spot {
                add(NMarkdownLinks.string(units, spot..<next))
                spot = next
            } else if !markup() {
                add("<")
                spot += 1
            }
        }
        close(downTo: 1)
    }

    // MARK: Building

    private mutating func add(_ text: String) {
        var text = Self.decoded(text)
        // A browser drops the line break right after `<pre>`.
        if open[open.count - 1].tag == "pre", open[open.count - 1].children.isEmpty, text.hasPrefix("\n") {
            text.removeFirst()
        }
        if text.isEmpty {
            return
        }
        if case .text(let before) = open[open.count - 1].children.last {
            open[open.count - 1].children[open[open.count - 1].children.count - 1] = .text(before + text)
        } else {
            open[open.count - 1].children.append(.text(text))
        }
    }

    /// Closes the innermost elements until `count` are left open.
    private mutating func close(downTo count: Int) {
        while open.count > max(1, count) {
            let last = open.removeLast()
            open[open.count - 1].children.append(.element(last))
        }
    }

    /// Closes the innermost of `tags`, unless one of `walls` is in between.
    private mutating func close(_ tags: Set<String>, walls: Set<String>) {
        var index = open.count - 1
        while index > 0, !walls.contains(open[index].tag) {
            if tags.contains(open[index].tag) {
                close(downTo: index)
                return
            }
            index -= 1
        }
    }

    private mutating func start(_ element: NHTMLElement) {
        let tag = element.tag
        if Self.blocks.contains(tag) {
            close(["p"], walls: Self.cells.union(["blockquote", "li", "div", "details", "table"]))
        }
        switch tag {
        case "li":
            close(["li"], walls: ["ul", "ol", "menu"])
        case "dt", "dd":
            close(["dt", "dd"], walls: ["dl"])
        case "td", "th":
            close(Self.cells, walls: ["tr", "table"])
        case "tr":
            close(["tr"], walls: ["table"])
        case "thead", "tbody", "tfoot":
            close(Self.sections, walls: ["table"])
        default:
            break
        }
        if Self.bare.contains(tag) {
            open[open.count - 1].children.append(.element(element))
        } else {
            open.append(element)
        }
    }

    // MARK: Reading

    /// Reads the tag or comment at `spot`. False when it is only a `<`.
    private mutating func markup() -> Bool {
        let next = spot + 1 < units.count ? units[spot + 1] : 0
        if next == NMarkdownUnit.bang || next == UInt16(ascii: "?") {
            let isComment = has("<!--", at: spot)
            spot = isComment ? after("-->", from: spot + 2) : after(">", from: spot)
            return true
        }
        let isEnd = next == NMarkdownUnit.slash
        var index = spot + (isEnd ? 2 : 1)
        guard index < units.count, units[index].isLetter else {
            return false
        }
        let name = word(&index) { !$0.isSpace && $0 != NMarkdownUnit.greater && $0 != NMarkdownUnit.slash }
        let attributes = attributes(&index)
        spot = index
        if isEnd {
            let walls: Set<String> = Self.cells.contains(name) || Self.sections.contains(name) || name == "tr"
                ? ["table"] : name == "table" ? [] : Self.cells
            close([name], walls: walls)
        } else if Self.dropped.contains(name) {
            skipContent(of: name)
        } else if !isStrict || name != "form" {
            start(NHTMLElement(tag: name, attributes: isStrict ? Self.strict(attributes) : attributes))
        }
        return true
    }

    private mutating func skipContent(of name: String) {
        if name == "embed" {
            return
        }
        let end = "</" + name
        while spot < units.count, !has(end, at: spot) {
            spot += 1
        }
        spot = after(">", from: spot)
    }

    /// The lowercased word at `index`, which moves past it.
    private func word(_ index: inout Int, while test: (UInt16) -> Bool) -> String {
        let start = index
        while index < units.count, test(units[index]) {
            index += 1
        }
        return NMarkdownLinks.string(units, start..<index).lowercased()
    }

    /// The attributes up to the tag's `>`, which `index` moves past.
    private func attributes(_ index: inout Int) -> [String: String] {
        var found: [String: String] = [:]
        while index < units.count {
            let unit = units[index]
            if unit == NMarkdownUnit.greater {
                index += 1
                break
            }
            if unit.isSpace || unit == NMarkdownUnit.slash || unit == NMarkdownUnit.equals {
                index += 1
                continue
            }
            let name = word(&index) {
                !$0.isSpace && $0 != NMarkdownUnit.greater && $0 != NMarkdownUnit.slash && $0 != NMarkdownUnit.equals
            }
            let text = Self.decoded(value(&index))
            if found[name] == nil, Self.isSafe(name, text) {
                found[name] = text
            }
        }
        return found
    }

    /// The value after an attribute's name, "" without one.
    private func value(_ index: inout Int) -> String {
        var next = skipSpace(from: index)
        guard next < units.count, units[next] == NMarkdownUnit.equals else {
            return ""
        }
        next = skipSpace(from: next + 1)
        guard next < units.count else {
            index = next
            return ""
        }
        let quote = units[next]
        let isQuoted = quote == NMarkdownUnit.quote || quote == NMarkdownUnit.tick
        let start = isQuoted ? next + 1 : next
        var end = start
        while end < units.count {
            let unit = units[end]
            if isQuoted ? unit == quote : unit.isSpace || unit == NMarkdownUnit.greater {
                break
            }
            end += 1
        }
        index = min(units.count, isQuoted ? end + 1 : end)
        return NMarkdownLinks.string(units, start..<end)
    }

    private func skipSpace(from start: Int) -> Int {
        units[start...].firstIndex { !$0.isSpace } ?? units.count
    }

    /// Whether `text` (ASCII, lowercase) is at `index`, in any case.
    private func has(_ text: String, at index: Int) -> Bool {
        guard index + text.utf16.count <= units.count else {
            return false
        }
        return zip(units[index...], text.utf16).allSatisfy { unit, wanted in
            unit == wanted || (unit.isLetter && unit | 0x20 == wanted)
        }
    }

    /// The index after the next `text`, or the end.
    private func after(_ text: String, from start: Int) -> Int {
        var index = start
        while index < units.count {
            if has(text, at: index) {
                return index + text.utf16.count
            }
            index += 1
        }
        return units.count
    }

    // MARK: Cleaning

    private static let address = NPattern("^(?:https?|mailto|ftps?|tel|callto|sms|cid|xmpp|matrix):")
    private static let scheme = NPattern("^[a-z][a-z0-9+.-]*:")
    private static let picture = NPattern("^(?:data|file):")

    /// Whether an attribute may stay: no handlers, and no address that runs code.
    private static func isSafe(_ name: String, _ value: String) -> Bool {
        if name.hasPrefix("on") {
            return false
        }
        guard name == "href" || name == "src" else {
            return true
        }
        let seen = value.unicodeScalars.filter { $0.value > 32 && !(127...160).contains($0.value) }
        let plain = String(String.UnicodeScalarView(seen))
        return !scheme.matches(plain) || address.matches(plain) || (name == "src" && picture.matches(plain))
    }

    /// `text` with its `&name;`s as their characters.
    private static func decoded(_ text: String) -> String {
        guard text.utf8.contains(UInt8(ascii: "&")) else {
            return text
        }
        let units = Array(text.utf16)
        var out: [UInt16] = []
        var spot = 0
        while spot < units.count {
            if units[spot] == NMarkdownUnit.amp, let found = NMarkdownEntity.at(spot, in: units) {
                out.append(contentsOf: found.text.utf16)
                spot = found.end
            } else {
                out.append(units[spot])
                spot += 1
            }
        }
        return String(decoding: out, as: UTF16.self)
    }
}
