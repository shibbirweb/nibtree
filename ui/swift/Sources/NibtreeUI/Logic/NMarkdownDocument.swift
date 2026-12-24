/// Markdown as HTML: what ui/web's `MarkdownView` gets from markdown-it (`html` and `linkify` on) with
/// `logic/markdownTasks.ts`. The HTML is not cleaned: `NHTMLReader` drops what must not be shown.
enum NMarkdownDocument {
    static func html(_ source: String) -> String {
        NMarkdownWriter.html(tokens(source))
    }

    static func tokens(_ source: String) -> [NMarkdownToken] {
        let blocks = NMarkdownBlocks(source)
        blocks.parse()
        var tokens = blocks.tokens
        for index in tokens.indices where tokens[index].kind == .inline {
            let words = NMarkdownInline.parse(tokens[index].content, references: blocks.references)
            tokens[index].children = linked(words)
        }
        addTasks(&tokens)
        return tokens
    }

    /// Turns the mail addresses in plain words into links.
    private static func linked(_ tokens: [NMarkdownToken]) -> [NMarkdownToken] {
        var out: [NMarkdownToken] = []
        var depth = 0
        for token in tokens {
            if token.tag == "a" {
                depth += token.kind == .open ? 1 : -1
            } else if token.kind == .html {
                depth = max(0, depth + NMarkdownInline.linkStep(token.content))
            }
            let mails = token.isText && depth == 0 ? NMarkdownLinks.mails(token.content) : []
            if mails.isEmpty {
                out.append(token)
                continue
            }
            let units = Array(token.content.utf16)
            var last = 0
            for mail in mails {
                let text = NMarkdownLinks.string(units, mail)
                let isWhole = text.lowercased().hasPrefix("mailto:")
                out.append(NMarkdownToken(kind: .text, content: NMarkdownLinks.string(units, last..<mail.lowerBound)))
                var open = NMarkdownToken(kind: .open, tag: "a")
                open.attributes = [("href", NMarkdownLinks.normalize(isWhole ? text : "mailto:" + text))]
                out.append(open)
                out.append(NMarkdownToken(kind: .text, content: text))
                out.append(NMarkdownToken(kind: .close, tag: "a"))
                last = mail.upperBound
            }
            out.append(NMarkdownToken(kind: .text, content: NMarkdownLinks.string(units, last..<units.count)))
        }
        return out
    }

    /// Whether an item's text starts with `[ ] ` or `[x] `, and the text after it.
    static func task(_ text: String) -> (isDone: Bool, rest: String)? {
        let units = Array(text.utf16)
        guard units.count > 3, units[0] == NMarkdownUnit.bracket, units[2] == NMarkdownUnit.endBracket,
            units[3].isBlank, let mark = text.dropFirst().first, " xX".contains(mark)
        else {
            return nil
        }
        let rest = units[3...].drop { $0.isBlank }
        return (mark != " ", String(decoding: rest, as: UTF16.self))
    }

    /// `- [ ]` and `- [x]` items become task boxes that know their source line, as in `useTaskLists`.
    private static func addTasks(_ tokens: inout [NMarkdownToken]) {
        for index in tokens.indices.dropFirst(2) {
            let item = tokens[index - 2]
            guard tokens[index].kind == .inline, item.kind == .open, item.tag == "li", tokens[index - 1].tag == "p",
                let first = tokens[index].children.first, first.isText, let task = task(first.content)
            else {
                continue
            }
            tokens[index].children[0].content = task.rest
            let box = NMarkdownToken(kind: .task, line: item.line, info: task.isDone ? "x" : "")
            tokens[index].children.insert(box, at: 0)
            tokens[index - 2].addClass("task-list-item")
            let list = tokens[..<(index - 2)].lastIndex {
                $0.kind == .open && ($0.tag == "ul" || $0.tag == "ol") && $0.level == item.level - 1
            }
            if let list, !tokens[list].attributes.contains(where: { $0.value == "contains-task-list" }) {
                tokens[list].addClass("contains-task-list")
            }
        }
    }
}
