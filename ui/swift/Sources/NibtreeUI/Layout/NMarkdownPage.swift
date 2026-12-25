import AppKit
import NibtreeTokens
import SwiftUI

/// Rendered Markdown before it has a width, shared by every view of the same text, with its last few sheets.
final class NMarkdownPage: @unchecked Sendable {
    private struct Key: Hashable {
        let html: String
        let variant: NMarkdownView.Variant
    }

    private struct Fit: Hashable {
        let width: CGFloat
        let turned: Set<Int>
    }

    /// `.md-body`'s own sizes in markdown.css, which `NRichEditorHost` gives an AppKit editor too.
    static let widest: CGFloat = 920
    static let padding = EdgeInsets(top: 20, leading: 32, bottom: 48, trailing: 32)

    /// The pages in use, and the HTML of the sources; both are emptied when their text passes `limit` characters.
    @MainActor private static var pages: [Key: NMarkdownPage] = [:]
    @MainActor private static var rendered: [String: String] = [:]
    @MainActor private static var held = 0
    private static let limit = 1_000_000

    /// The fonts changed.
    @MainActor
    static func forget() {
        pages = [:]
        rendered = [:]
        held = 0
    }

    /// How many widths a page remembers: enough to go back and forth while a window is resized.
    private static let fits = 4

    let boxes: [NMarkdownBox]
    let links: [String]
    let variant: NMarkdownView.Variant
    /// How many `<details>` it has.
    let folds: Int
    /// In a preview, its local images' paths and its diagrams' sources.
    let files: Set<String>
    let diagrams: Set<String>
    /// Whether its sheets say where each block's words are.
    private let isTraced: Bool
    @MainActor private var sheets: [Fit: NMarkdownSheet] = [:]

    @MainActor
    static func shared(source: String, variant: NMarkdownView.Variant) -> NMarkdownPage {
        NFontSettings.shared.watch()
        if let html = rendered[source] {
            return shared(html: html, variant: variant)
        }
        let html = NMarkdownDocument.html(source)
        let page = shared(html: html, variant: variant)
        rendered[source] = html
        return page
    }

    @MainActor
    static func shared(html: String, variant: NMarkdownView.Variant) -> NMarkdownPage {
        NFontSettings.shared.watch()
        let key = Key(html: html, variant: variant)
        if let page = pages[key] {
            return page
        }
        let size = html.utf8.count
        if held + size > limit {
            pages = [:]
            rendered = [:]
            held = 0
        }
        let page = NMarkdownPage(html: html, variant: variant)
        pages[key] = page
        held += size
        return page
    }

    @MainActor
    convenience init(html: String, variant: NMarkdownView.Variant) {
        self.init(nodes: NHTMLReader.read(html), variant: variant)
    }

    @MainActor
    init(nodes: [NHTMLNode], variant: NMarkdownView.Variant = .document, media: NMarkdownMedia? = nil) {
        var builder = NMarkdownBuilder(variant: variant, media: media)
        boxes = builder.page(nodes)
        links = builder.links
        folds = builder.folds
        files = builder.files
        diagrams = builder.diagrams
        self.variant = variant
        isTraced = false
    }

    /// The rich editor's page.
    init(boxes: [NMarkdownBox], links: [String], files: Set<String>, diagrams: Set<String>) {
        self.boxes = boxes
        self.links = links
        self.files = files
        self.diagrams = diagrams
        variant = .document
        folds = 0
        isTraced = true
    }

    private var padding: EdgeInsets { variant == .document ? Self.padding : EdgeInsets() }

    /// The page laid out `width` points wide, a document in the middle of it.
    @MainActor
    func sheet(width: CGFloat, turned: Set<Int>) -> NMarkdownSheet {
        let fit = Fit(width: width, turned: turned)
        if let sheet = sheets[fit] {
            return sheet
        }
        let outer = variant == .document ? min(width, Self.widest) : width
        let padding = padding
        let sheet = NMarkdownSheet(isTraced: isTraced)
        var flow = NMarkdownFlow(sheet: sheet, variant: variant, turned: turned)
        let height = flow.place(
            boxes, at: CGPoint(x: (width - outer) / 2 + padding.leading, y: padding.top),
            width: max(0, outer - padding.leading - padding.trailing))
        sheet.size = CGSize(width: width, height: height + padding.top + padding.bottom)
        if sheets.count >= Self.fits {
            sheets = [:]
        }
        sheets[fit] = sheet
        return sheet
    }

    /// The width when nothing limits it: the widest block's, and never past a document's own limit.
    @MainActor
    func naturalWidth(turned: Set<Int>) -> CGFloat {
        let flow = NMarkdownFlow(sheet: NMarkdownSheet(), variant: variant, turned: turned)
        let width = flow.bounds(boxes).most + padding.leading + padding.trailing
        return variant == .document ? min(width, Self.widest) : width
    }

    // MARK: For VoiceOver

    /// One block's words, with the links and the tasks in them.
    struct Part {
        var text: String
        let isTitle: Bool
        var links: [(address: String, words: String)] = []
        var tasks: [(line: Int, isDone: Bool)] = []
        var fold: Int?
    }

    func parts(turned: Set<Int>) -> [Part] {
        boxes.flatMap { parts($0, turned) }
    }

    private func parts(_ box: NMarkdownBox, _ turned: Set<Int>) -> [Part] {
        switch box.content {
        case .boxes, .fold: (box.children(turned) ?? []).flatMap { parts($0, turned) }
        case .lines(let lines), .code(let lines, _): [part(lines)]
        case .table(let table):
            table.rows.flatMap { $0 }.flatMap(\.boxes).flatMap { parts($0, turned) }
        case .diagram, .none: []
        }
    }

    private func part(_ lines: NMarkdownLines) -> Part {
        let text = (lines.text as String).replacingOccurrences(of: "\u{FFFC}", with: "")
        var part = Part(
            text: text.trimmingCharacters(in: .whitespacesAndNewlines), isTitle: lines.strut.weight != .regular)
        var last: Int?
        for span in lines.spans {
            switch span.object {
            case .task(let line, let isDone, _): part.tasks.append((line, isDone))
            case .fold(let id, _): part.fold = id
            case .note(let text): part.text += (part.text.isEmpty ? "" : " ") + text
            case .picture, .waiting, .blocked, nil: break
            }
            guard let link = span.face.link else {
                continue
            }
            let words = lines.text.substring(
                with: NSRange(location: span.range.lowerBound, length: span.range.count))
            if link == last {
                part.links[part.links.count - 1].words += words
            } else {
                part.links.append((links[link], words))
            }
            last = link
        }
        return part
    }
}
