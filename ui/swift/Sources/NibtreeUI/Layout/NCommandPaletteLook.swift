import NibtreeTokens
import SwiftUI

/// `wide` is for Search Everywhere's longer rows: wider and lower, with a taller field.
public enum NCommandPaletteSize: String, CaseIterable, Sendable {
    case normal, wide
}

/// The field's height: `compact` is a little lower (Recent Files).
public enum NCommandPaletteFieldSize: String, CaseIterable, Sendable {
    case normal, compact
}

/// `warning` is for a note such as an index still loading.
public enum NCommandPaletteStatusTone: String, CaseIterable, Sendable {
    case faint, warning
}

/// A command palette's sizes and words, from CommandPalette.svelte's rules. Rows, section titles and the empty message
/// are all equally high, so the list's height is arithmetic.
struct NCommandPaletteLook: Sendable {
    /// The popup's `1px solid` border, and the lines between its parts.
    nonisolated static let border: CGFloat = NPopupBox.border
    /// WebKit's own `padding: 1px` on a text field, which CommandPalette.svelte leaves.
    nonisolated static let inputPadding: CGFloat = 1.0
    nonisolated static let iconSize = NIconSize.normal
    /// The most of the field the status takes (`max-width: 45%`).
    nonisolated static let statusShare: CGFloat = 0.45
    /// The web's `z-index`: over the window layers, under the message dialogs.
    nonisolated static let layer: Double = 885

    /// A line of the list: a section's title or an item.
    struct Line: Identifiable, Sendable {
        enum Kind: Sendable {
            case section(NTextSpec)
            case item(Int)
        }

        let id: String
        let kind: Kind
    }

    let size: NCommandPaletteSize
    let fieldSize: NCommandPaletteFieldSize
    let lines: [Line]
    /// Shown in place of the lines when there are none.
    let message: NTextSpec
    /// Nil when there is no status.
    let status: NTextSpec?
    let placeholder: String
    /// What is typed: its font and line.
    let font: NTypography.FontKey
    let line: NLineBox

    @MainActor
    init(
        items: [NPaletteItem], placeholder: String, status: String, statusTone: NCommandPaletteStatusTone,
        emptyText: String, fieldSize: NCommandPaletteFieldSize, size: NCommandPaletteSize
    ) {
        let spec = { (text: String, font: NTypography.FontKey, truncate: Bool, tone: GMColorToken) in
            NTextSpec(
                text: text, font: font, kerning: 0, tabular: false, truncate: truncate,
                line: NTextMetrics.lineBox(font, lineHeight: nil), tone: tone, strike: false)
        }
        let compact = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.compact)
        let font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.title)
        self.size = size
        self.fieldSize = fieldSize
        lines = Self.lines(items)
        message = spec(emptyText, NTypography.FontKey(GMTextStyles.body), false, .textFaint)
        self.status = status.isEmpty ? nil : spec(status, compact, true, statusTone == .warning ? .warning : .textFaint)
        self.placeholder = placeholder
        self.font = font
        line = NTextMetrics.lineBox(font, lineHeight: nil)
    }

    /// A title goes before the first item of each section.
    @MainActor
    private static func lines(_ items: [NPaletteItem]) -> [Line] {
        let style = GMTextStyles.sectionLabel
        let font = NTypography.FontKey(style)
        let line = NTextMetrics.lineBox(font, lineHeight: style.lineHeight)
        var lines: [Line] = []
        for (index, item) in items.enumerated() {
            if let section = item.section, !section.isEmpty, index == 0 || items[index - 1].section != section {
                let title = NTextSpec(
                    text: style.uppercase ? section.uppercased() : section, font: font,
                    kerning: style.letterSpacing * font.size, tabular: false, truncate: false, line: line,
                    tone: .textFaint, strike: false)
                lines.append(Line(id: "section \(index)", kind: .section(title)))
            }
            lines.append(Line(id: rowId(item), kind: .item(index)))
        }
        return lines
    }

    static func rowId(_ item: NPaletteItem) -> String { "item \(item.id)" }

    var radius: CGFloat { size == .wide ? GMRadius.dialog : GMCommandPaletteTokens.radius }

    /// The popup's width in a room, which leaves some of the window at both sides.
    func width(in room: CGSize) -> CGFloat {
        let chosen = size == .wide ? GMCommandPaletteTokens.wideWidth : GMCommandPaletteTokens.width
        return max(0, min(chosen, room.width - 2 * GMSpace.s8))
    }

    func top(in room: CGSize) -> CGFloat {
        size == .wide ? room.height * 0.12 : GMCommandPaletteTokens.top
    }

    /// The field's height with the line under it. `compact` wins over `wide`, as the later rule does on the web.
    var fieldHeight: CGFloat {
        if fieldSize == .compact {
            return GMCommandPaletteTokens.compactFieldHeight
        }
        return size == .wide ? GMCommandPaletteTokens.wideFieldHeight : GMCommandPaletteTokens.fieldHeight
    }

    var fieldInsets: EdgeInsets {
        EdgeInsets(
            top: 0, leading: GMCommandPaletteTokens.fieldPaddingX, bottom: Self.border,
            trailing: size == .wide
                ? GMCommandPaletteTokens.wideFieldPaddingRight : GMCommandPaletteTokens.fieldPaddingX)
    }

    /// The row under the field: its content starts after the indent, in line with what is typed above.
    var replaceRow: NStackLayout {
        var insets = fieldInsets
        insets.leading +=
            GMCommandPaletteTokens.replaceIndent + GMCommandPaletteTokens.replaceIndentWidth + GMSpace.s4
        return NStackLayout(
            axis: .horizontal, spacing: GMSpace.s4, align: .center, justify: .start, insets: insets,
            height: size == .wide ? GMCommandPaletteTokens.replaceFieldHeight : GMCommandPaletteTokens.fieldHeight)
    }

    /// The title bar above the field.
    static var headRow: NStackLayout {
        NStackLayout(
            axis: .horizontal, spacing: GMCommandPaletteTokens.headGap, align: .center, justify: .start,
            insets: EdgeInsets(
                top: GMCommandPaletteTokens.headPaddingY, leading: GMCommandPaletteTokens.headPaddingLeft,
                bottom: GMCommandPaletteTokens.headPaddingY + border,
                trailing: GMCommandPaletteTokens.headPaddingRight))
    }

    /// The scope tabs above the field.
    static var scopesRow: NStackLayout {
        NStackLayout(
            axis: .horizontal, spacing: GMCommandPaletteTokens.scopesGap, align: .center, justify: .start,
            insets: EdgeInsets(
                top: GMCommandPaletteTokens.scopesPaddingTop, leading: GMCommandPaletteTokens.scopesPaddingLeft,
                bottom: border, trailing: GMCommandPaletteTokens.scopesPaddingRight))
    }

    /// The list's lines, or the caller's results, in the list's padding.
    static var listColumn: NStackLayout {
        let padding = GMCommandPaletteTokens.listPadding
        return NStackLayout(
            axis: .vertical, spacing: 0, align: .stretch, justify: .start,
            insets: EdgeInsets(top: padding, leading: padding, bottom: padding, trailing: padding))
    }

    /// The list with every line, its padding included.
    var listHeight: CGFloat {
        CGFloat(max(1, lines.count)) * GMCommandPaletteTokens.rowHeight + 2 * GMCommandPaletteTokens.listPadding
    }

    /// The most the list takes before it scrolls.
    func listCap(in room: CGSize) -> CGFloat {
        min(GMCommandPaletteTokens.maxHeight, room.height * 0.6)
    }

    func scrolls(in room: CGSize) -> Bool { listHeight > listCap(in: room) }

    /// Whether the list scrolls in every room, however high.
    var alwaysScrolls: Bool { listHeight > GMCommandPaletteTokens.maxHeight }
}
