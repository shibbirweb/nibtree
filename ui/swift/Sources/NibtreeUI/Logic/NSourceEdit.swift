import Foundation

/// One change to a file's text, in UTF-16 units: ui/web's `SourceEdit` (markdown/richSync.ts).
public struct NSourceEdit: Equatable, Sendable {
    public let from: Int
    public let to: Int
    public let insert: String

    public init(from: Int, to: Int, insert: String) {
        self.from = from
        self.to = to
        self.insert = insert
    }

    /// The one edit that turns `before` into `after`: what is between their common start and their common end. Nil when
    /// they are the same. It never splits a surrogate pair, so it is valid text on its own.
    public init?(from before: String, to after: String) {
        guard let edit = Self.between(Array(before.utf16), Array(after.utf16)) else {
            return nil
        }
        self = edit
    }

    static func between(_ before: [UInt16], _ after: [UInt16]) -> NSourceEdit? {
        if before == after {
            return nil
        }
        let shortest = min(before.count, after.count)
        var start = 0
        while start < shortest, before[start] == after[start] {
            start += 1
        }
        if start > 0, UTF16.isLeadSurrogate(before[start - 1]) {
            start -= 1
        }
        var (end, endAfter) = (before.count, after.count)
        while end > start, endAfter > start, before[end - 1] == after[endAfter - 1] {
            end -= 1
            endAfter -= 1
        }
        if end < before.count, UTF16.isTrailSurrogate(before[end]) {
            end += 1
            endAfter += 1
        }
        return NSourceEdit(from: start, to: end, insert: String(decoding: after[start..<endAfter], as: UTF16.self))
    }

    /// `source` with the edit made.
    public func applied(to source: String) -> String {
        let units = Array(source.utf16)
        let start = min(max(0, from), units.count)
        let end = min(max(start, to), units.count)
        return String(decoding: Array(units[..<start]) + Array(insert.utf16) + Array(units[end...]), as: UTF16.self)
    }
}

/// What the rich editor does not take: front matter, which it keeps as written and never shows, and the files it only
/// shows, with ui/web's words for why (markdown/rich/markdown-rich-mode.ts).
enum NRichLimits {
    static let tooLarge = "This file is too large for the rich editor. Edit it in the text editor."
    static let references =
        "This file has reference-style links, which the rich editor cannot keep exactly. Edit it in the text editor."
    static let footnotes =
        "This file has footnotes, which the rich editor cannot keep exactly. Edit it in the text editor."
    /// The largest file, in bytes.
    static let largest = 600 * 1024

    private static let frontMatter = NPattern(
        "\\A---[ \\t]*\\r?\\n[\\s\\S]*?\\r?\\n(?:---|\\.\\.\\.)[ \\t]*(?:\\r?\\n|\\z)")
    private static let footnote = NPattern("(?m)^\\[\\^[^\\]]+\\]:\\s+")
    private static let reference = NPattern("(?m)^\\[[^\\]]+\\]:\\s+\\S+")
    private static let code = NPattern("`+[^`\\n]*`+")

    /// The front matter (`---` to `---` at the very top) and the text after it.
    static func split(_ source: String) -> (frontMatter: String, body: String) {
        guard source.hasPrefix("---"), let found = frontMatter.first(source) else {
            return ("", source)
        }
        let units = Array(source.utf16)
        return (
            NMarkdownLinks.string(units, 0..<found.length),
            NMarkdownLinks.string(units, found.length..<units.count)
        )
    }

    /// Why the text is only shown, or nil when it can be edited. HTML never is a reason here: each piece of it stays in
    /// the document as it is written.
    static func reason(_ body: String) -> String? {
        if body.utf8.count > largest {
            return tooLarge
        }
        guard body.contains("]:") else {
            return nil
        }
        let words = withoutCode(body)
        // The web asks in this order, and a footnote reads as a reference too.
        if reference.matches(words) {
            return references
        }
        return footnote.matches(words) ? footnotes : nil
    }

    private static func withoutCode(_ body: String) -> String {
        var fence: Character?
        var kept: [String] = []
        let lines = body.replacingOccurrences(of: "\r\n", with: "\n").split(
            separator: "\n", omittingEmptySubsequences: false)
        for line in lines {
            let text = line.drop { $0 == " " || $0 == "\t" }
            if let mark = ["`", "~"].first(where: { text.hasPrefix(String(repeating: $0, count: 3)) })?.first {
                fence = fence == mark ? nil : mark
                kept.append("")
            } else if fence == nil {
                kept.append(withoutChips(String(line)))
            } else {
                kept.append("")
            }
        }
        return kept.joined(separator: "\n")
    }

    private static func withoutChips(_ line: String) -> String {
        guard line.contains("`") else {
            return line
        }
        let units = Array(line.utf16)
        var (out, last) = ("", 0)
        for range in code.all(line) {
            out += NMarkdownLinks.string(units, last..<range.location)
            last = range.location + range.length
        }
        return out + NMarkdownLinks.string(units, last..<units.count)
    }
}
