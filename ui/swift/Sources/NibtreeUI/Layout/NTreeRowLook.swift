import NibtreeTokens
import SwiftUI

/// Everything a tree row draws, worked out once from its props as TreeRow.svelte's classes do, and where each part
/// goes in a row of a given width (CSS flex: only the name gives way; the detail and the mark take the free room as
/// their left margins).
struct NTreeRowLook: Sendable {
    /// `.cut`'s and an ignored picture's `opacity: 0.5`.
    nonisolated static let fadedShare = 0.5
    /// `.drop-target`'s `color-mix(... 14%, transparent)`.
    nonisolated static let dropShare = 0.14
    /// The ignored mark's tooltip.
    nonisolated static let ignoredTitle = "Ignored by git"

    /// What sits at the row's end.
    enum Mark: Sendable {
        case badge(NTextSpec)
        case dot
        case ignored
    }

    let name: NTextSpec
    let tag: NTextSpec?
    let mark: Mark?
    let icon: GMIconName?
    /// The dot's color; without a tone it draws nothing but keeps its room, as on the web.
    let tone: GMColorToken?
    let iconTone: GMColorToken
    let isFolder: Bool
    let expanded: Bool
    let selected: Bool
    let focused: Bool
    let open: Bool
    let dropTarget: Bool
    let cut: Bool
    let ignored: Bool
    let renaming: Bool
    let indent: CGFloat
    let title: String?
    let badgeTitle: String?

    @MainActor
    init<Node: NTreeNode>(
        row: NTreeRowData<Node>, icon: GMIconName?, selected: Bool, focused: Bool, decoration: NTreeDecoration?,
        renaming: Bool, dropTarget: Bool
    ) {
        let decoration = decoration ?? NTreeDecoration()
        let font: NTypography.FontKey
        var kerning: CGFloat = 0
        if decoration.root {
            font = NTypography.FontKey(
                GMTextStyles.body, size: GMFontSize.xsmall, weight: GMFontWeight.bold, italic: decoration.ignored)
            kerning = GMLetterSpacing.label * GMFontSize.xsmall
        } else {
            font = NTypography.FontKey(
                GMTextStyles.body, weight: decoration.repo ? GMFontWeight.semibold : nil, italic: decoration.ignored)
        }
        name = NTextSpec(
            text: decoration.root ? row.node.label.uppercased() : row.node.label, font: font, kerning: kerning,
            tabular: false, truncate: true, line: NTextMetrics.lineBox(font, lineHeight: nil),
            tone: decoration.tone?.token ?? (decoration.ignored ? .textFaint : .text), strike: decoration.strike)
        tag = decoration.tag.flatMap { $0.isEmpty ? nil : NTag.spec($0, variant: .outline, size: .small) }
        if let badge = decoration.badge, !badge.isEmpty {
            let mono = NTypography.FontKey(
                GMTextStyles.body, size: GMFontSize.compact, weight: GMFontWeight.bold, mono: true)
            mark = .badge(
                NTextSpec(
                    text: badge, font: mono, kerning: 0, tabular: false, truncate: false,
                    line: NTextMetrics.lineBox(mono, lineHeight: nil), tone: decoration.tone?.token ?? .text,
                    strike: false))
        } else if decoration.dot {
            mark = .dot
        } else {
            mark = decoration.ignored ? .ignored : nil
        }
        self.icon = icon
        tone = decoration.tone?.token
        iconTone = decoration.ignored ? .textFaint : decoration.repo ? .accent : .textDim
        isFolder = row.isFolder
        expanded = row.expanded
        self.selected = selected
        self.focused = focused
        self.open = decoration.open
        self.dropTarget = dropTarget
        cut = decoration.cut
        ignored = decoration.ignored
        self.renaming = renaming
        indent = GMTreeTokens.indent + CGFloat(row.depth) * GMTreeTokens.indentStep
        title = decoration.title
        badgeTitle = decoration.badgeTitle
    }

    @MainActor
    private func width(_ spec: NTextSpec) -> CGFloat {
        NTextMetrics.width(of: spec.text, font: spec.font, kerning: spec.kerning)
    }

    /// The tag's box, border and padding included.
    @MainActor
    var tagWidth: CGFloat? {
        tag.map { width($0) + 2 * NTagBox(variant: .outline, size: .small).textOrigin.x }
    }

    /// A badge's or ignored mark's column, or a dot with the room on its right.
    var markWidth: CGFloat? {
        switch mark {
        case .badge, .ignored: GMTreeTokens.badgeWidth
        case .dot: GMTreeTokens.dotSize + GMTreeTokens.dotInset
        case nil: nil
        }
    }

    /// The part of the row the mark's own tooltip covers.
    private var markHelp: String? {
        switch mark {
        case .badge, .dot: badgeTitle
        case .ignored: Self.ignoredTitle
        case nil: nil
        }
    }

    /// Where the parts of a row go: each one's left edge, and the name's room.
    struct Parts: Equatable {
        var chevron: CGFloat = 0
        var icon: CGFloat?
        var name: CGFloat = 0
        var nameWidth: CGFloat = 0
        var tag: CGFloat?
        var detail: CGFloat?
        var mark: CGFloat?
    }

    /// The width of the row's own icon, or of the Tree's (`custom`).
    private func iconWidth(custom: CGFloat?) -> CGFloat? {
        custom ?? (icon == nil ? nil : NIconSize.normal.points)
    }

    /// Whether the mark is pushed to the end by itself: after a detail a badge or dot follows it `--space-3` on, but
    /// the ignored mark keeps its `margin-left: auto`.
    private func markPushed(detail: CGFloat?) -> Bool {
        if case .ignored = mark {
            return true
        }
        return mark != nil && detail == nil
    }

    /// The fixed items after the name, each with the gap before it, and the row's right padding.
    @MainActor
    private func tail(detail: CGFloat?) -> CGFloat {
        let items = [tagWidth, detail, markWidth].compactMap { $0 }.reduce(0) { $0 + GMTreeTokens.gap + $1 }
        let after = mark != nil && !markPushed(detail: detail) ? GMSpace.s3 : 0
        return items + after + GMTreeTokens.paddingRight
    }

    /// The room before the name: the indent, the chevron's column and the icon with their gaps.
    private func lead(icon: CGFloat?) -> CGFloat {
        indent + GMTreeTokens.chevron + GMTreeTokens.gap
            + (iconWidth(custom: icon).map { $0 + GMTreeTokens.gap } ?? 0)
    }

    /// The row's parts in `rowWidth`; `icon` and `detail` are the widths of the Tree's own icon and detail.
    @MainActor
    func parts(width rowWidth: CGFloat, icon: CGFloat?, detail: CGFloat?) -> Parts {
        let gap = GMTreeTokens.gap
        var parts = Parts()
        parts.chevron = indent
        if iconWidth(custom: icon) != nil {
            parts.icon = indent + GMTreeTokens.chevron + gap
        }
        parts.name = lead(icon: icon)
        let room = max(0, rowWidth - parts.name - tail(detail: detail))
        // The rename field is `flex: 1`; a name is as wide as its text and gives way.
        parts.nameWidth = renaming ? room : min(room, width(name))
        let pushed = markPushed(detail: detail)
        let autos = (detail == nil ? 0 : 1) + (pushed ? 1 : 0)
        let share = autos == 0 ? 0 : (room - parts.nameWidth) / CGFloat(autos)
        var x = parts.name + parts.nameWidth
        if let tagWidth {
            parts.tag = x + gap
            x += gap + tagWidth
        }
        if let detail {
            parts.detail = x + gap + share
            x += gap + share + detail
        }
        if mark != nil {
            parts.mark = x + gap + (pushed ? share : GMSpace.s3)
        }
        return parts
    }

    /// The row's width with nothing on offer; `field` is the rename field's own width.
    @MainActor
    func naturalWidth(icon: CGFloat?, detail: CGFloat?, field: CGFloat?) -> CGFloat {
        lead(icon: icon) + (field ?? width(name)) + tail(detail: detail)
    }

    /// The tooltip at `x`: the mark's over the mark, else the row's.
    func help(at x: CGFloat, parts: Parts) -> String? {
        if let markHelp, let left = parts.mark, let markWidth, x >= left, x <= left + markWidth {
            return markHelp
        }
        return title
    }
}

/// Where the layout put a tree row, and the widths of the Tree's own icon and detail.
final class NTreeRowPlaced: @unchecked Sendable {
    var origin = CGPoint.zero
    var width: CGFloat = 0
    var icon: CGFloat?
    var detail: CGFloat?
}
