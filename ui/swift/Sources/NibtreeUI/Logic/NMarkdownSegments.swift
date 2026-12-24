import Foundation

/// Markdown as the HTML of a preview: a port of ui/web's markdown/render.ts. Every block carries `data-line` (its first
/// source line) for the scroll sync, headings get GitHub's ids, code is highlighted, and an image keeps its path in
/// `data-gm-src`. One segment per top-level block, or for the blocks raw HTML leaves open around them, so a tag left
/// open never reaches the blocks after it.
struct NMarkdownSegments {
    let segments: [String]
    /// How many lines the source has, at least one.
    let lineCount: Int

    private static let comment = NPattern("<!--[\\s\\S]*?-->")
    private static let tag = NPattern("</?[a-z][a-z0-9-]*\\b[^>]*>")
    private static let bare: Set<String> = [
        "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr",
    ]

    /// `highlight` gets a fence's code and language, and returns HTML, or nil for plain code.
    init(_ source: String, highlight: (_ code: String, _ language: String) -> String?) {
        lineCount = source.utf8.reduce(1) { $0 + ($1 == UInt8(ascii: "\n") ? 1 : 0) }
        var tokens = NMarkdownDocument.tokens(source)
        Self.addHeadingIds(&tokens)
        var segments: [String] = []
        var start = 0
        var openTags = 0
        for index in tokens.indices {
            let token = tokens[index]
            if token.kind == .html, token.level == 0 {
                openTags = max(0, openTags + Self.balance(token.content))
            }
            tokens[index] = Self.marked(token, highlight)
            if token.level == 0, token.kind != .open, openTags == 0 {
                segments.append(NMarkdownWriter.html(Array(tokens[start...index])))
                start = index + 1
            }
        }
        if start < tokens.count {
            segments.append(NMarkdownWriter.html(Array(tokens[start...])))
        }
        self.segments = segments
    }

    /// The segments as cleaned elements, each in the `md-block` the web gives it.
    var nodes: [NHTMLNode] {
        segments.map { html in
            .element(
                NHTMLElement(
                    tag: "div", attributes: ["class": "md-block"], children: NHTMLReader.read(html, strict: true)))
        }
    }

    // MARK: Tokens

    private static func marked(
        _ token: NMarkdownToken, _ highlight: (_ code: String, _ language: String) -> String?
    ) -> NMarkdownToken {
        var token = token
        let line = " data-line=\"\(token.line)\""
        switch token.kind {
        case .open where token.tag != "td" && token.tag != "th":
            token.attributes.append((name: "data-line", value: String(token.line)))
        case .fence:
            token.content = fence(token, line: line, highlight)
            token.kind = .html
        case .codeBlock:
            token.content = "<pre\(line)><code>\(NMarkdownWriter.escape(token.content))</code></pre>\n"
            token.kind = .html
        case .html where token.content == "<hr>\n":
            token.content = "<hr\(line)>\n"
        case .inline:
            for index in token.children.indices where token.children[index].kind == .image {
                for place in token.children[index].attributes.indices
                where token.children[index].attributes[place].name == "src" {
                    token.children[index].attributes[place].name = "data-gm-src"
                }
            }
        default:
            break
        }
        return token
    }

    private static func fence(
        _ token: NMarkdownToken, line: String, _ highlight: (_ code: String, _ language: String) -> String?
    ) -> String {
        let info = NMarkdownLinks.unescape(token.info).split(whereSeparator: \.isWhitespace).first
        let language = info.map { String($0) } ?? ""
        let plain = NMarkdownWriter.escape(token.content)
        if language.lowercased() == "mermaid" {
            return "<div class=\"md-mermaid\"\(line)><pre class=\"md-mermaid-source\">\(plain)</pre></div>\n"
        }
        let code = language.isEmpty ? plain : highlight(token.content, language) ?? plain
        let name = language.isEmpty ? "" : " class=\"language-\(NMarkdownWriter.escape(language))\""
        return "<pre class=\"md-code\"\(line)><code\(name)>\(code)</code></pre>\n"
    }

    private static func addHeadingIds(_ tokens: inout [NMarkdownToken]) {
        var slugs = NMarkdownSlugs()
        for index in tokens.indices.dropLast()
        where tokens[index].kind == .open && tokens[index].tag.count == 2 && tokens[index].tag.hasPrefix("h") {
            let words = tokens[index + 1].children.filter { [.text, .special, .code].contains($0.kind) }
            let slug = slugs.next(words.map(\.content).joined())
            tokens[index].attributes.append((name: "id", value: NMarkdownTargets.idPrefix + slug))
        }
    }

    /// How many tags a raw HTML block leaves open; negative when it closes earlier ones.
    static func balance(_ html: String) -> Int {
        let text = NSMutableString(string: html)
        for range in comment.all(html).reversed() {
            text.deleteCharacters(in: range)
        }
        return tag.all(text as String).reduce(0) { depth, range in
            let written = text.substring(with: range)
            let isEnd = written.hasPrefix("</")
            let name = written.dropFirst(isEnd ? 2 : 1).prefix { $0.isLetter || $0.isNumber || $0 == "-" }
            if written.hasSuffix("/>") || bare.contains(name.lowercased()) {
                return depth
            }
            return depth + (isEnd ? -1 : 1)
        }
    }
}

/// GitHub's heading ids: lower case, punctuation dropped, spaces as hyphens, and "-1", "-2" for repeats.
struct NMarkdownSlugs {
    private var known: [String: Int] = [:]

    static func slug(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var slug = String.UnicodeScalarView()
        for scalar in trimmed.unicodeScalars {
            if scalar == " " {
                slug.append("-")
            } else if scalar == "-" || stays(scalar) {
                slug.append(scalar)
            }
        }
        return String(slug)
    }

    /// Letters, marks, numbers and the marks that join words, such as "_".
    private static func stays(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter, .nonspacingMark,
            .spacingMark, .enclosingMark, .decimalNumber, .letterNumber, .otherNumber, .connectorPunctuation:
            true
        default:
            false
        }
    }

    mutating func next(_ text: String) -> String {
        let original = Self.slug(text)
        var slug = original
        while known[slug] != nil {
            let count = (known[original] ?? 0) + 1
            known[original] = count
            slug = "\(original)-\(count)"
        }
        known[slug] = 0
        return slug
    }
}

extension NHTMLReader {
    /// The attributes a preview keeps (ui/web markdown/sanitize.ts): no styles, and ids with GitHub's prefix.
    static func strict(_ attributes: [String: String]) -> [String: String] {
        var kept = attributes
        kept["style"] = nil
        for name in ["id", "name"] {
            if let id = kept[name], !id.isEmpty, !id.hasPrefix(NMarkdownTargets.idPrefix) {
                kept[name] = NMarkdownTargets.idPrefix + id
            }
        }
        return kept
    }
}
