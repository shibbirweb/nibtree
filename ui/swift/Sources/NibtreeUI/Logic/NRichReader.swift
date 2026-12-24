import Foundation

/// Reads Markdown into the blocks of a rich document, from the same tokens the preview is written from.
struct NRichReader {
    private var document = NRichDocument([NRichBlock(id: 0)])
    private var blocks: [NRichBlock] = []
    private var path: [NRichContainer] = []
    /// How many blocks there were when each container opened.
    private var counts: [Int] = []
    private var kind = NRichBlock.Kind.paragraph
    private var loose: Set<Int> = []
    private var aligns: [Int: [NRichAlign]] = [:]
    /// The line each block of the top level starts on.
    private var starts: [Int] = []

    static func read(_ markdown: String) -> (document: NRichDocument, starts: [Int]) {
        var reader = NRichReader()
        for token in NMarkdownDocument.tokens(markdown) {
            reader.read(token)
        }
        return (NRichDocument(reader.finished(), lastId: reader.document.newId()), reader.starts)
    }

    /// The plain form of what is at the top level of `markdown`.
    static func tops(_ markdown: String) -> [[NRichBlock]] {
        read(markdown).document.tops
    }

    private func finished() -> [NRichBlock] {
        blocks.map { block in
            var block = block
            for depth in block.path.indices {
                let container = block.path[depth]
                if case .list(let isNumbered, let start, _) = container.kind, loose.contains(container.id) {
                    block.path[depth].kind = .list(isNumbered: isNumbered, start: start, isLoose: true)
                } else if let aligns = aligns[container.id] {
                    block.path[depth].kind = .table(aligns)
                }
            }
            return block
        }
    }

    // MARK: Blocks

    private mutating func read(_ token: NMarkdownToken) {
        if token.level == 0, token.kind != .close, token.kind != .reference {
            starts.append(token.line)
        }
        switch token.kind {
        case .open: open(token)
        case .close: close(token)
        case .inline: words(token)
        case .codeBlock: add(.code(""), Self.code(token.content))
        case .fence: add(.code(NMarkdownBlocks.trimmed(token.info)), Self.code(token.content))
        case .html:
            if token.content == "<hr>\n" {
                add(.rule)
            } else {
                add(.html(Self.withoutEnd(token.content)))
            }
        default: break
        }
    }

    private mutating func add(_ kind: NRichBlock.Kind, _ text: NRichText = NRichText()) {
        blocks.append(NRichBlock(id: document.newId(), path: path, kind: kind, text: text))
    }

    private static func withoutEnd(_ text: String) -> String {
        var units = Array(text.utf16)
        while units.last == .newline {
            units.removeLast()
        }
        return String(decoding: units, as: UTF16.self)
    }

    /// A block of code without the newline that ends it.
    private static func code(_ text: String) -> NRichText {
        let units = Array(text.utf16)
        return NRichText(units.last == .newline ? units[..<(units.count - 1)] : units[...])
    }

    private mutating func open(_ token: NMarkdownToken) {
        switch token.tag {
        case "blockquote": enter(.quote)
        case "ul": enter(.list(isNumbered: false, start: 1, isLoose: false))
        case "ol":
            let start = token.attributes.first { $0.name == "start" }.flatMap { Int($0.value) }
            enter(.list(isNumbered: true, start: start ?? 1, isLoose: false))
        case "li": enter(.item(isDone: nil))
        case "table": enter(.table([]))
        case "tr": enter(.row)
        case "th", "td":
            if token.tag == "th", let table = path.last(where: \.isTable) {
                let style = token.attributes.first { $0.name == "style" }?.value ?? ""
                let align = NRichAlign(rawValue: style.replacingOccurrences(of: "text-align:", with: "")) ?? .natural
                aligns[table.id, default: []].append(align)
            }
            kind = .paragraph
            enter(.cell(isTitle: token.tag == "th"))
        case "p":
            kind = .paragraph
            if !token.hidden, let item = path.last, item.isItem {
                loose.insert(path[path.count - 2].id)
            }
        case "h1", "h2", "h3", "h4", "h5", "h6":
            kind = .heading(Int(token.tag.dropFirst()) ?? 1)
        default: break
        }
    }

    private mutating func enter(_ kind: NRichContainer.Kind) {
        path.append(document.container(kind))
        counts.append(blocks.count)
    }

    private mutating func close(_ token: NMarkdownToken) {
        guard ["blockquote", "ul", "ol", "li", "table", "tr", "th", "td"].contains(token.tag), !path.isEmpty else {
            return
        }
        if counts.removeLast() == blocks.count {
            // An item with nothing in it still has a place for the caret.
            add(.paragraph)
        }
        path.removeLast()
    }

    private mutating func words(_ token: NMarkdownToken) {
        if let box = token.children.first, box.kind == .task, let item = path.last, item.isItem {
            path[path.count - 1].kind = .item(isDone: box.info == "x")
        }
        add(kind, Self.text(token.children))
        kind = .paragraph
    }

    // MARK: Words

    static func text(_ tokens: [NMarkdownToken]) -> NRichText {
        var out = NRichText()
        var styles = [NRichStyle()]
        for token in tokens {
            var style = styles.last ?? NRichStyle()
            switch token.kind {
            case .open:
                mark(token, &style)
                styles.append(style)
            case .close:
                if styles.count > 1 {
                    styles.removeLast()
                }
            case .text, .special:
                out.append(NRichText(token.content, style: style))
            case .code:
                style.marks = .code
                out.append(NRichText(token.content, style: style))
            case .html:
                style.marks.insert(.raw)
                out.append(NRichText(token.content, style: style))
            case .softBreak:
                out.append(NRichText("\n", style: style))
            case .hardBreak:
                out.append(NRichText(NRichAtom.lineBreak, style: style))
            case .image:
                func value(_ name: String) -> String { token.attributes.first { $0.name == name }?.value ?? "" }
                let image = NRichAtom.image(address: value("src"), alt: value("alt"), title: value("title"))
                out.append(NRichText(image, style: style))
            case .inline, .codeBlock, .fence, .reference, .task: break
            }
        }
        return out
    }

    private static func mark(_ token: NMarkdownToken, _ style: inout NRichStyle) {
        switch token.tag {
        case "strong": style.marks.insert(.bold)
        case "em": style.marks.insert(.italic)
        case "s": style.marks.insert(.strike)
        case "a":
            func value(_ name: String) -> String { token.attributes.first { $0.name == name }?.value ?? "" }
            style.link = NRichLink(address: value("href"), title: value("title"))
        default: break
        }
    }
}
