/// Whole lines (`moveLine`, `copyLine` and `deleteLine` of `@codemirror/commands`).
extension NCodeEdits {
    /// Option+Up and Option+Down. Lines at the end of the text stay, and so do their carets: CodeMirror loses those.
    package func moved(down: Bool) -> NCodeEdit? {
        var (changes, next): ([NCodeChange], [NCodeCaret]) = ([], carets.all)
        for block in blocks {
            let line = down ? block.lines.upperBound + 1 : block.lines.lowerBound - 1
            guard starts.indices.contains(line) else {
                continue
            }
            let (own, other) = (units(of: block.lines), units(of: line))
            let words = string(other)
            if down {
                changes.append(NCodeChange(at: own.lowerBound, words + "\n"))
                changes.append(NCodeChange(own.upperBound..<other.upperBound, ""))
            } else {
                changes.append(NCodeChange(other.lowerBound..<own.lowerBound, ""))
                changes.append(NCodeChange(at: own.upperBound, "\n" + words))
            }
            let shift = down ? other.count + 1 : -other.count - 1
            for index in block.carets {
                let caret = next[index]
                next[index] = NCodeCaret(
                    anchor: min(text.count, caret.anchor + shift), head: min(text.count, caret.head + shift))
            }
        }
        return edit(changes, NCodeCarets(next, main: carets.mainIndex))
    }

    /// Shift+Option+Up and Shift+Option+Down.
    package func copied(down: Bool) -> NCodeEdit? {
        let changes = blocks.map { block in
            let own = units(of: block.lines)
            return down
                ? NCodeChange(at: own.lowerBound, string(own) + "\n")
                : NCodeChange(at: own.upperBound, "\n" + string(own))
        }
        return edit(changes, carets.moved(by: NCodeChanges(changes), after: down))
    }

    /// Shift+Cmd+K. A caret stays in its column on the line that comes up.
    package func deleted() -> NCodeEdit? {
        var (changes, next): ([NCodeChange], [NCodeCaret]) = ([], [])
        for block in blocks {
            let own = units(of: block.lines)
            let isLast = block.lines.upperBound == starts.count - 1
            changes.append(
                own.lowerBound > 0
                    ? NCodeChange(own.lowerBound - 1..<own.upperBound, "")
                    : NCodeChange(0..<min(text.count, own.upperBound + 1), ""))
            for index in block.carets {
                let head = carets.all[index].head
                guard !isLast else {
                    next.append(NCodeCaret(own.upperBound))
                    continue
                }
                let line = units(of: block.lines.upperBound + 1)
                next.append(NCodeCaret(line.lowerBound + min(head - starts[self.line(at: head)], line.count)))
            }
        }
        let carets = NCodeCarets(next, main: carets.mainIndex)
        return edit(changes, carets.moved(by: NCodeChanges(changes)))
    }
}
