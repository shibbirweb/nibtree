import AppKit
import NibtreeTokens
import SwiftUI

/// How a stretch of rendered Markdown is written: what CSS hands down from a block to the words in it.
struct NMarkdownFace: Hashable, Sendable {
    enum Family: Sendable {
        case ui, code
        /// The browser's own `monospace`, which `<pre>` starts from.
        case fixed
    }

    enum Align: Sendable {
        case leading, center, trailing
    }

    /// Words on a box of their own: `code` and `kbd`.
    enum Chip: Hashable, Sendable {
        case code, key
    }

    var size: CGFloat
    var lineHeight: Double
    var weight = Font.Weight.regular
    var family = Family.ui
    var isItalic = false
    var tone = GMColorToken.text
    var align = Align.leading
    /// The link the words belong to, by its place in the page's list.
    var link: Int?
    var isStruck = false
    var isUnderlined = false
    var chip: Chip?
    /// Tells two chips side by side apart.
    var chipId = 0
    /// How far the words stand above the line's own baseline (`sup`), or below it.
    var raise: CGFloat = 0

    var key: NTypography.FontKey {
        NTypography.FontKey(
            GMTextStyles.body, size: size, weight: weight, mono: family == .code,
            family: family == .fixed ? "Menlo" : nil, italic: isItalic)
    }

    /// The colors of highlighted code: the `tok-*` classes in styles/code.css.
    mutating func paint(classes: String) {
        for name in classes.split(separator: " ") {
            switch name {
            case "tok-keyword": tone = .tokKeyword
            case "tok-bool", "tok-atom": tone = .tokConstant
            case "tok-operator": tone = .tokOperator
            case "tok-string", "tok-string2", "tok-literal": tone = .tokString
            case "tok-number": tone = .tokNumber
            case "tok-comment":
                tone = .tokComment
                isItalic = true
            case "tok-typeName", "tok-className", "tok-namespace": tone = .tokType
            case "tok-function", "tok-macroName": tone = .tokFunction
            case "tok-propertyName", "tok-labelName": tone = .tokProperty
            case "tok-meta": tone = .tokMeta
            case "tok-tagName": tone = .tokTag
            case "tok-attributeName": tone = .tokAttr
            case "tok-heading", "tok-strong": weight = .semibold
            case "tok-emphasis": isItalic = true
            case "tok-link", "tok-url": isUnderlined = true
            case "tok-invalid": tone = .tokInvalid
            default: break
            }
        }
    }

    /// CSS `bolder`.
    mutating func embolden() {
        weight = weight == .regular || weight == .medium ? .bold : .black
    }
}

/// How much room a face takes above and below the baseline of its line.
struct NMarkdownMetrics {
    /// The line's own height, and its baseline from the top.
    let height: CGFloat
    let baseline: CGFloat
    /// The room around the baseline with the font's sizes in whole points, as WebKit adds up a line of several fonts.
    let above: CGFloat
    let below: CGFloat
    let ascent: CGFloat
    let descent: CGFloat
    let xHeight: CGFloat

    private struct Key: Hashable {
        let font: NTypography.FontKey
        let lineHeight: Double
    }

    @MainActor private static var known: [Key: NMarkdownMetrics] = [:]

    /// The fonts changed.
    @MainActor
    static func forget() {
        known = [:]
    }

    @MainActor
    static func of(_ face: NMarkdownFace) -> NMarkdownMetrics {
        let key = Key(font: face.key, lineHeight: face.lineHeight)
        if let metrics = known[key] {
            return metrics
        }
        let font = NTypography.nsFont(face.key)
        let height = snapped(CGFloat(face.lineHeight) * face.size)
        let ascent = font.ascender.rounded()
        let descent = (-font.descender).rounded()
        // The line's box counts with the font's exact numbers, so smaller code in a line does not make it taller.
        let above = (height - font.ascender + font.descender) / 2 + font.ascender
        let metrics = NMarkdownMetrics(
            height: height, baseline: above, above: above, below: height - above, ascent: ascent, descent: descent,
            xHeight: font.xHeight)
        known[key] = metrics
        return metrics
    }

    /// WebKit's layout counts in 1/64 points.
    private static func snapped(_ value: CGFloat) -> CGFloat { (value * 64).rounded(.down) / 64 }
}

extension NMarkdownView.Variant {
    /// The words of the page itself (`.md-body` and `.md-notes`).
    var pageFace: NMarkdownFace {
        switch self {
        case .document: NMarkdownFace(size: NTypography.uiSize + 1, lineHeight: GMLineHeight.loose)
        case .notes: NMarkdownFace(size: GMFontSize.ui, lineHeight: GMLineHeight.sample)
        }
    }

    /// The room beside and above a chip's words, its border included.
    func chipPadding(_ chip: NMarkdownFace.Chip, size: CGFloat) -> (x: CGFloat, top: CGFloat, bottom: CGFloat) {
        switch (self, chip) {
        case (.notes, .code): (GMSpace.s2, 0, 0)
        case (.notes, .key): (0, 0, 0)
        case (.document, .code): (0.4 * size, 0.15 * size, 0.15 * size)
        case (.document, .key): (0.4 * size + 1, 0.1 * size + 1, 0.1 * size + 2)
        }
    }

    /// The face of an inline element's words. `isPre` is inside a `<pre>`.
    func face(_ element: NHTMLElement, in outer: NMarkdownFace, isPre: Bool, chipId: Int) -> NMarkdownFace {
        var face = outer
        switch element.tag {
        case "strong", "b":
            face.embolden()
        case "em", "i", "cite", "var", "dfn":
            face.isItalic = true
        case "del", "s", "strike":
            face.isStruck = true
        case "u", "ins":
            face.isUnderlined = true
        case "small", "big":
            face.size = element.tag == "small" ? outer.size / 1.2 : outer.size * 1.2
        case "sub", "sup":
            // WebKit's `sub` and `super`, from the size of the words around them.
            face.raise += element.tag == "sub" ? -(outer.size / 5 + 1) : outer.size / 3 + 1
            face.size = outer.size / 1.2
        case "span":
            face.paint(classes: element.attributes["class"] ?? "")
        case "code", "kbd", "samp", "tt":
            code(element.tag, &face, isPre: isPre, chipId: chipId)
        default:
            break
        }
        return face
    }

    private func code(_ tag: String, _ face: inout NMarkdownFace, isPre: Bool, chipId: Int) {
        if tag == "tt" || (self == .notes && tag != "code") {
            face.family = .fixed
            return
        }
        face.family = .code
        let hasChip = tag == "kbd" || (tag == "code" && (self == .notes || !isPre))
        if self == .notes {
            face.size *= 0.92
        } else if tag != "code" || !isPre {
            face.size *= 0.875
        }
        if hasChip {
            face.chip = tag == "kbd" ? .key : .code
            face.chipId = chipId
        }
    }
}
