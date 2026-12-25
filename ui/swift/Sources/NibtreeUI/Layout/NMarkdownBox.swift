import NibtreeTokens
import SwiftUI

/// One block of rendered Markdown with the CSS that sizes it.
struct NMarkdownBox {
    indirect enum Content {
        case boxes([NMarkdownBox])
        case lines(NMarkdownLines)
        /// Code, which scrolls sideways when a line is wider than the page. The number tells such blocks apart.
        case code(NMarkdownLines, id: Int)
        case table(NMarkdownTable)
        /// A `<details>`: its summary, then what it hides.
        case fold(id: Int, isOpen: Bool, summary: [NMarkdownBox], rest: [NMarkdownBox])
        /// A preview's drawn diagram, in the middle and never wider than the page.
        case diagram(NMarkdownPicture)
        /// Only its own height, such as a rule.
        case none
    }

    enum Marker {
        case disc, circle, square
        case number(Int)
        /// A task of the rich editor, by its item: its box is in the list's indent, beside the first line.
        case task(Int, isDone: Bool)
    }

    var top: CGFloat = 0
    var bottom: CGFloat = 0
    /// Room on both sides, outside the box.
    var side: CGFloat = 0
    /// More room at its left, for what a `<details>` hides.
    var indent: CGFloat = 0
    var padding = EdgeInsets()
    /// The line at a quote's left.
    var bar: CGFloat = 0
    /// The line under a big heading.
    var isUnderlined = false
    /// A rule's height, in the color of borders.
    var rule: CGFloat = 0
    var marker: Marker?
    /// A color its box has a touch of, such as red under an error.
    var fill: GMColorToken?
    /// In a preview: its first source line, the ids a link may scroll to, and the diagram to draw in its place.
    var line: Int?
    var names: [String] = []
    var diagram: String?
    /// In the rich editor: a block without words of its own, and the language at the end of code.
    var atom: Int?
    var language: String?
    /// The words of an item with none of its own, which still has a line.
    var face: NMarkdownFace
    var content = Content.none

    /// What is in it now, given the folds the reader turned.
    func children(_ turned: Set<Int>) -> [NMarkdownBox]? {
        switch content {
        case .boxes(let boxes): boxes
        case .fold(let id, let isOpen, let summary, let rest): isOpen != turned.contains(id) ? summary + rest : summary
        case .lines, .code, .table, .diagram, .none: nil
        }
    }

    /// The margin above it. Like CSS, a first child's margin joins its parent's when no padding is between.
    func above(_ turned: Set<Int>) -> CGFloat {
        guard padding.top == 0, let first = children(turned)?.first else {
            return top
        }
        return max(top, first.above(turned))
    }

    func below(_ turned: Set<Int>) -> CGFloat {
        guard padding.bottom == 0, !isUnderlined, let last = children(turned)?.last else {
            return bottom
        }
        return max(bottom, last.below(turned))
    }
}

/// A table's rows and the sizes of its grid.
struct NMarkdownTable {
    struct Cell {
        let boxes: [NMarkdownBox]
        let fill: GMColorToken?
        let isFaint: Bool
    }

    let id: Int
    let rows: [[Cell]]
    /// Each row's source line, in a preview.
    let lines: [Int?]
    let columns: Int
    /// The line between cells (`border-collapse`), or the empty gap of a table without a style.
    let gap: CGFloat
    let isRuled: Bool
    let paddingX: CGFloat
    let paddingY: CGFloat
}

/// Collects the words of one block as CSS reads them: a run of spaces and line breaks is one space, and none is left
/// at a line's ends. Code keeps every space, its tabs as spaces up to every eighth column.
struct NMarkdownWords {
    private static let tab = 8

    let strut: NMarkdownFace
    let isPre: Bool
    private var text = ""
    private var length = 0
    private var column = 0
    private var last = Character(" ")
    private var spans: [NMarkdownLines.Span] = []
    private var lead: CGFloat = 0

    init(strut: NMarkdownFace, isPre: Bool) {
        self.strut = strut
        self.isPre = isPre
    }

    mutating func add(_ words: String, face: NMarkdownFace) {
        var kept = ""
        for character in words {
            let isSpace = character == " " || character == "\n" || character == "\t" || character == "\r\n"
                || character == "\r"
            if !isPre {
                if !isSpace {
                    kept.append(character)
                    last = character
                } else if last != " ", last != "\n" {
                    kept.append(" ")
                    last = " "
                }
            } else if character == "\t" {
                let count = Self.tab - column % Self.tab
                kept.append(String(repeating: " ", count: count))
                column += count
            } else {
                kept.append(character)
                column = character == "\n" ? 0 : column + 1
            }
        }
        if !kept.isEmpty {
            append(kept, face: face, object: nil)
        }
    }

    mutating func add(_ object: NMarkdownObject, face: NMarkdownFace) {
        append("\u{FFFC}", face: face, object: object)
        last = "\u{FFFC}"
    }

    mutating func lineBreak(face: NMarkdownFace) {
        append("\n", face: face, object: nil)
        last = "\n"
        column = 0
    }

    /// Starts a chip: its room goes before the next words.
    mutating func openChip(_ room: CGFloat) {
        lead = room
    }

    mutating func closeChip(_ room: CGFloat, face: NMarkdownFace) {
        lead = 0
        if let index = spans.indices.last, spans[index].face.chipId == face.chipId {
            spans[index].trail += room
        }
    }

    private mutating func append(_ words: String, face: NMarkdownFace, object: NMarkdownObject?) {
        text += words
        let end = length + words.utf16.count
        if object == nil, lead == 0, let index = spans.indices.last, spans[index].object == nil,
            spans[index].trail == 0, spans[index].face == face {
            spans[index].range = spans[index].range.lowerBound..<end
        } else {
            spans.append(NMarkdownLines.Span(range: length..<end, face: face, object: object, lead: lead))
            lead = 0
        }
        length = end
    }

    /// The block's lines, or nil when it has no words.
    func lines() -> NMarkdownLines? {
        if !isPre, text.allSatisfy({ $0 == " " }) {
            return nil
        }
        return length == 0 ? nil : NMarkdownLines(text: text, spans: spans, strut: strut, wraps: !isPre)
    }
}
