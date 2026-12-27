import AppKit
import CoreText
import NibtreeCode
import NibtreeTokens
import SwiftUI

/// A source cut into lines and colored, shared by every code view and resting editor that shows it. A line's Core Text
/// line is made when it is first drawn, so a long file costs little until it is scrolled.
final class NCodePage: @unchecked Sendable {
    /// Neighboring characters drawn alike.
    struct Run: Equatable, Sendable {
        let text: String
        let ink: NCodeInk
    }

    /// Where its lines are shown: `.cm-scroller` of an editor has the weight people set, a code view has not.
    enum Place: Hashable, Sendable {
        case editor, view
    }

    private struct Key: Hashable {
        let source: String
        let language: NCodeLanguage
        let place: Place
    }

    private struct FontKey: Hashable {
        let bold, italic: Bool
        let place: Place
    }

    /// CodeMirror's `tab-size`.
    static let tabSize = 4
    nonisolated private static let toneKey = NSAttributedString.Key("NibtreeCodeTone")
    nonisolated private static let underlineKey = NSAttributedString.Key("NibtreeCodeUnderline")

    /// The pages in use, emptied when their text passes `limit` characters.
    @MainActor private static var pages: [Key: NCodePage] = [:]
    @MainActor private static var held = 0
    private static let limit = 2_000_000

    let rows: [[Run]]
    private let place: Place
    /// The longest line's width.
    let width: CGFloat
    @MainActor private var lines: [Int: CTLine] = [:]

    @MainActor
    static func shared(_ source: String, language: NCodeLanguage, in place: Place = .editor) -> NCodePage {
        NFontSettings.shared.watch()
        let key = Key(source: source, language: language, place: place)
        if let page = pages[key] {
            return page
        }
        let size = source.utf8.count
        if held + size > limit {
            pages.removeAll()
            held = 0
        }
        let page = NCodePage(source, language: language, in: place)
        pages[key] = page
        held += size
        return page
    }

    @MainActor
    private init(_ source: String, language: NCodeLanguage, in place: Place) {
        self.place = place
        let texts = NCodeLines.editor(source, tabSize: Self.tabSize)
        let inks = NCodeHighlight.inks(texts.joined(separator: "\n"), of: language)
        var start = 0
        let rows = texts.map { text -> [Run] in
            let runs = Self.runs(text, inks: inks, from: start)
            start += text.utf16.count + 1
            return runs
        }
        self.rows = rows
        // Every character of the code font is as wide, so only a line with others has to be measured.
        let advance = Self.advance
        width = zip(texts, rows).map { text, runs in
            let units = text.utf8.count
            return units == text.utf16.count
                ? CGFloat(units) * advance
                : CGFloat(CTLineGetTypographicBounds(Self.line(runs, in: place), nil, nil, nil))
        }.max() ?? 0
    }

    private static func runs(_ text: String, inks: [NCodeInk], from start: Int) -> [Run] {
        let units = Array(text.utf16)
        var runs: [Run] = []
        var from = 0
        while from < units.count {
            let ink = inks[start + from]
            var to = from + 1
            while to < units.count, inks[start + to] == ink {
                to += 1
            }
            runs.append(Run(text: String(decoding: units[from..<to], as: UTF16.self), ink: ink))
            from = to
        }
        return runs
    }

    // MARK: Fonts

    @MainActor private static var fonts: [FontKey: NSFont] = [:]

    /// The width of one character.
    @MainActor static var advance: CGFloat {
        if let knownAdvance {
            return knownAdvance
        }
        let advance = NTextMetrics.width(of: "0", font: NCodeFont.numbers, kerning: 0)
        knownAdvance = advance
        return advance
    }

    @MainActor private static var knownAdvance: CGFloat?

    /// The fonts changed.
    @MainActor
    static func forget() {
        pages = [:]
        held = 0
        fonts = [:]
        knownAdvance = nil
    }

    /// The code font, whose ligatures are off unless the settings turn them on, as in the web's `.cm-content`. Bold is
    /// code.css's 200 over the weight people set, which CSS keeps below 1000.
    @MainActor
    static func font(_ ink: NCodeInk, in place: Place = .editor) -> NSFont {
        let key = FontKey(bold: ink.bold, italic: ink.italic, place: place)
        if let font = fonts[key] {
            return font
        }
        let code = NCodeFont.current
        let weight = ink.bold ? min(1000, code.weight + 200) : place == .editor ? code.weight : 400
        var font = NSampleFont.font(family: nil, size: code.size, weight: weight, ligatures: code.ligatures)
        if ink.italic {
            let traits = font.fontDescriptor.symbolicTraits.union(.italic)
            font = NSFont(descriptor: font.fontDescriptor.withSymbolicTraits(traits), size: font.pointSize) ?? font
        }
        fonts[key] = font
        return font
    }

    // MARK: Drawing

    @MainActor
    private static func line(_ runs: [Run], in place: Place) -> CTLine {
        let built = NSMutableAttributedString()
        for run in runs {
            var attributes: [NSAttributedString.Key: Any] = [
                .font: font(run.ink, in: place),
                NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
                toneKey: NSNumber(value: run.ink.tone.rawValue),
            ]
            if run.ink.underline {
                attributes[underlineKey] = true
            }
            built.append(NSAttributedString(string: run.text, attributes: attributes))
        }
        return CTLineCreateWithAttributedString(built)
    }

    @MainActor
    private func line(_ row: Int) -> CTLine {
        if let line = lines[row] {
            return line
        }
        let line = Self.line(rows[row], in: place)
        lines[row] = line
        return line
    }

    /// Draws one line with its baseline at `baseline`, which must be on a whole device pixel.
    @MainActor
    func draw(_ row: Int, x: CGFloat, baseline: CGFloat, palette: Palette, in cg: CGContext) {
        if !rows[row].isEmpty {
            Self.draw(line(row), x: x, baseline: baseline, palette: palette, in: cg)
        }
    }

    /// Draws the units `part` of a line, such as one row of a wrapped one.
    @MainActor
    func draw(_ row: Int, part: Range<Int>, x: CGFloat, baseline: CGFloat, palette: Palette, in cg: CGContext) {
        var (runs, start): ([Run], Int) = ([], 0)
        for run in rows[row] {
            let units = Array(run.text.utf16)
            let kept = part.clamped(to: start..<start + units.count)
            if !kept.isEmpty {
                let slice = units[(kept.lowerBound - start)..<(kept.upperBound - start)]
                runs.append(Run(text: String(decoding: slice, as: UTF16.self), ink: run.ink))
            }
            start += units.count
        }
        if !runs.isEmpty {
            Self.draw(Self.line(runs, in: place), x: x, baseline: baseline, palette: palette, in: cg)
        }
    }

    /// A line's units, and where each starts from its left edge, with the end of the last one.
    @MainActor
    func measure(_ row: Int) -> (units: [UInt16], offsets: [CGFloat]) {
        let units = rows[row].flatMap { Array($0.text.utf16) }
        if units.allSatisfy({ $0 < 0x80 }) {
            return (units, (0...units.count).map { CGFloat($0) * Self.advance })
        }
        let line = line(row)
        return (units, (0...units.count).map { CTLineGetOffsetForStringIndex(line, $0, nil) })
    }

    @MainActor
    private static func draw(_ line: CTLine, x: CGFloat, baseline: CGFloat, palette: Palette, in cg: CGContext) {
        cg.saveGState()
        cg.setShouldSmoothFonts(false)
        cg.textMatrix = .identity
        cg.translateBy(x: x, y: baseline)
        cg.scaleBy(x: 1, y: -1)
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let tone = (attributes[toneKey] as? NSNumber).flatMap { NCodeInk.Tone(rawValue: $0.uint8Value) }
            cg.setFillColor(palette.cgColor((tone ?? .plain).color))
            cg.textPosition = .zero
            CTRunDraw(run, cg, CFRange(location: 0, length: 0))
            if attributes[underlineKey] != nil {
                underline(run, in: cg)
            }
        }
        cg.restoreGState()
    }

    /// A point thick, where the font puts it below the baseline.
    @MainActor
    private static func underline(_ run: CTRun, in cg: CGContext) {
        var start = CGPoint.zero
        CTRunGetPositions(run, CFRange(location: 0, length: 1), &start)
        let width = CGFloat(CTRunGetTypographicBounds(run, CFRange(location: 0, length: 0), nil, nil, nil))
        let drop = (-font(.plain).underlinePosition).rounded()
        cg.fill(CGRect(x: start.x, y: -drop - 1, width: width, height: 1))
    }

    /// Lines as SwiftUI's own text, which can be selected.
    @MainActor
    func text(_ range: Range<Int>, palette: Palette) -> AttributedString {
        var text = AttributedString()
        for row in range {
            if row > range.lowerBound {
                text.append(AttributedString("\n"))
            }
            for run in rows[row] {
                var part = AttributedString(run.text)
                part.swiftUI.font = Font(Self.font(run.ink, in: place) as CTFont)
                part.swiftUI.foregroundColor = palette.color(run.ink.tone.color)
                if run.ink.underline {
                    part.swiftUI.underlineStyle = .single
                }
                text.append(part)
            }
        }
        return text
    }
}

extension NCodeInk.Tone {
    var color: GMColorToken {
        switch self {
        case .plain: .text
        case .keyword: .tokKeyword
        case .constant: .tokConstant
        case .symbol: .tokOperator
        case .string: .tokString
        case .number: .tokNumber
        case .comment: .tokComment
        case .type: .tokType
        case .function: .tokFunction
        case .property: .tokProperty
        case .meta: .tokMeta
        case .invalid: .tokInvalid
        case .tag: .tokTag
        case .attribute: .tokAttr
        }
    }
}
