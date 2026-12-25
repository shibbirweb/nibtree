import Foundation

/// The UTF-16 units that mean something in Markdown. The parser works on units, as markdown-it does.
enum NMarkdownUnit {
    static let tab = UInt16(ascii: "\t")
    static let space = UInt16(ascii: " ")
    static let bang = UInt16(ascii: "!")
    static let quote = UInt16(ascii: "\"")
    static let hash = UInt16(ascii: "#")
    static let amp = UInt16(ascii: "&")
    static let tick = UInt16(ascii: "'")
    static let open = UInt16(ascii: "(")
    static let close = UInt16(ascii: ")")
    static let star = UInt16(ascii: "*")
    static let plus = UInt16(ascii: "+")
    static let dash = UInt16(ascii: "-")
    static let dot = UInt16(ascii: ".")
    static let slash = UInt16(ascii: "/")
    static let colon = UInt16(ascii: ":")
    static let less = UInt16(ascii: "<")
    static let equals = UInt16(ascii: "=")
    static let greater = UInt16(ascii: ">")
    static let bracket = UInt16(ascii: "[")
    static let backslash = UInt16(ascii: "\\")
    static let endBracket = UInt16(ascii: "]")
    static let underscore = UInt16(ascii: "_")
    static let backtick = UInt16(ascii: "`")
    static let pipe = UInt16(ascii: "|")
    static let tilde = UInt16(ascii: "~")

    /// The marks `text` stops at, where another inline rule may start.
    static let stops = Set("\n!#$%&*+-:<=>@[\\]^_`{}~".utf16)
    static let punctuation = Set("!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~".utf16)
}

extension UInt16 {
    /// A space or a tab, the only ones that count at the start of a Markdown line.
    var isBlank: Bool { self == NMarkdownUnit.space || self == NMarkdownUnit.tab }
}

/// One piece of parsed Markdown: a tag that opens or closes, or something between tags.
struct NMarkdownToken {
    enum Kind {
        case open, close, inline, codeBlock, fence, html, reference
        case text, special, code, softBreak, hardBreak, image, task
    }

    var kind: Kind
    var tag = ""
    var attributes: [(name: String, value: String)] = []
    var content = ""
    var children: [NMarkdownToken] = []
    /// A block's own tag, not one inside a paragraph.
    var block = false
    /// A tight list's paragraph, whose tags are not written.
    var hidden = false
    var level = 0
    /// The source line it starts on (0-based).
    var line = 0
    /// A fence's language, or whether a task is done (`x`).
    var info = ""

    var isText: Bool { kind == .text }

    mutating func addClass(_ name: String) {
        if let index = attributes.firstIndex(where: { $0.name == "class" }) {
            attributes[index].value += " " + name
        } else {
            attributes.append(("class", name))
        }
    }
}

/// A regular expression, compiled once and shared.
struct NPattern: @unchecked Sendable {
    private let expression: NSRegularExpression?

    init(_ pattern: String) {
        expression = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }

    func matches(_ text: String) -> Bool {
        first(text) != nil
    }

    /// The whole of the first match, in UTF-16 units.
    func first(_ text: String) -> NSRange? {
        let all = NSRange(location: 0, length: text.utf16.count)
        return expression?.firstMatch(in: text, options: [], range: all)?.range
    }

    func all(_ text: String) -> [NSRange] {
        let all = NSRange(location: 0, length: text.utf16.count)
        return expression?.matches(in: text, options: [], range: all).map(\.range) ?? []
    }
}

/// Writes tokens as HTML the way markdown-it's renderer does, line breaks included.
enum NMarkdownWriter {
    static func html(_ tokens: [NMarkdownToken]) -> String {
        var html = ""
        for index in tokens.indices {
            write(tokens, index, to: &html)
        }
        return html
    }

    static func escape(_ text: String) -> String {
        guard text.utf8.contains(where: { $0 == 38 || $0 == 60 || $0 == 62 || $0 == 34 }) else {
            return text
        }
        return text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static func write(_ tokens: [NMarkdownToken], _ index: Int, to html: inout String) {
        let token = tokens[index]
        switch token.kind {
        case .open, .close:
            writeTag(tokens, index, to: &html)
        case .inline:
            html += self.html(token.children)
        case .text, .special:
            html += escape(token.content)
        case .html:
            html += token.content
        case .code:
            html += "<code>\(escape(token.content))</code>"
        case .codeBlock:
            html += "<pre><code>\(escape(token.content))</code></pre>\n"
        case .fence:
            let language = NMarkdownLinks.unescape(token.info).split(whereSeparator: \.isWhitespace).first
            let name = language.map { " class=\"language-\(escape(String($0)))\"" } ?? ""
            html += "<pre><code\(name)>\(escape(token.content))</code></pre>\n"
        case .softBreak:
            html += "\n"
        case .hardBreak:
            html += "<br>\n"
        case .image:
            html += "<img\(attributes(token))>"
        case .task:
            html += "<input type=\"checkbox\" class=\"task-list-item-checkbox\" data-task-line=\"\(token.line)\""
            html += token.info == "x" ? " checked> " : "> "
        case .reference:
            break
        }
    }

    private static func attributes(_ token: NMarkdownToken) -> String {
        token.attributes.map { " \($0.name)=\"\(escape($0.value))\"" }.joined()
    }

    private static func writeTag(_ tokens: [NMarkdownToken], _ index: Int, to html: inout String) {
        let token = tokens[index]
        if token.hidden {
            return
        }
        let opens = token.kind == .open
        if token.block, opens, let last = tokens[..<index].last(where: { $0.kind != .reference }),
            last.hidden, last.kind == .close {
            html += "\n"
        }
        html += (opens ? "<" : "</") + token.tag + attributes(token) + ">"
        guard token.block else {
            return
        }
        if opens, let next = tokens[(index + 1)...].first(where: { $0.kind != .reference }) {
            if next.kind == .inline || next.hidden || (next.kind == .close && next.tag == token.tag) {
                return
            }
        }
        html += "\n"
    }
}
