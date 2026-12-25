import CoreText
import NibtreeTokens
import SwiftUI

/// Everything a palette row draws, worked out once from its item as PaletteRow.svelte's markup does, and where each
/// part goes in a row of a given width (CSS flex: the title and the folder share what the others leave).
struct NPaletteRowLook: Sendable {
    /// The `<kbd>`'s `1px solid` border.
    nonisolated static let kbdBorder = 1.0

    /// What the row shows before its title.
    enum Lead: Sendable {
        case prefix(NTextSpec)
        case badge(NTextSpec, NSymbolBadge.Tone)
        case fileIcon(NFileIconView)
        case icon(GMIconName)
    }

    /// The parts of a row, in their order on it.
    enum Part: Int, CaseIterable, Sendable {
        case indent, lead, title, check, reason, container, dirty, detail, folder, keys, end
    }

    /// A shown part's flex basis, and whether it grows (`flex: 1`) or shrinks (`flex: 0 1 auto`).
    struct Flex: Sendable {
        let part: Part
        let basis: CGFloat
        var grows = false
        var shrinks = false
    }

    /// A part's spot on the row: its left edge and width.
    struct Slot: Sendable {
        var x: CGFloat
        var width: CGFloat
    }

    let item: NPaletteItem
    let selected: Bool
    let lead: Lead?
    let title: NPaletteRich
    let folder: NPaletteRich?
    let reason: NTextSpec?
    let container: NTextSpec?
    let detail: NTextSpec?
    let keys: NTextSpec?
    let placed = NPaletteRowPlaced()

    @MainActor
    init(item: NPaletteItem, selected: Bool) {
        let spec = { (text: String, font: NTypography.FontKey, tone: GMColorToken, lineHeight: Double?) in
            NTextSpec(
                text: text, font: font, kerning: 0, tabular: false, truncate: true,
                line: NTextMetrics.lineBox(font, lineHeight: lineHeight), tone: tone, strike: false)
        }
        let kbdLine = GMCommandPaletteTokens.kbdLineHeight / GMFontSize.compact
        let kbdTone: GMColorToken = item.disabled ? .textFaint : .textDim
        if let prefix = item.prefix {
            let font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.compact, mono: true)
            lead = .prefix(spec(prefix.isEmpty ? "..." : prefix, font, kbdTone, kbdLine))
        } else if let badge = item.badge {
            let font = NTypography.FontKey(
                GMTextStyles.body, size: GMFontSize.micro, weight: GMFontWeight.bold, mono: true)
            lead = .badge(spec(badge.letter, font, .panel, nil), badge.tone)
        } else if let fileIcon = item.fileIcon {
            lead = .fileIcon(fileIcon)
        } else {
            lead = item.icon.map { .icon($0) }
        }
        var pieces: [NPaletteRich.Piece] = []
        if let category = item.category, !category.isEmpty {
            pieces.append(NPaletteRich.Piece(text: category, ranges: item.categoryRanges, dim: true))
            pieces.append(NPaletteRich.Piece(text: ":", ranges: [], dim: true))
            pieces.append(NPaletteRich.Piece(text: " ", ranges: [], dim: false))
        }
        pieces.append(NPaletteRich.Piece(text: item.title, ranges: item.ranges, dim: false))
        title = NPaletteRich(pieces: pieces, size: NTypography.uiSize)
        folder = item.folder.flatMap { text in
            text.isEmpty
                ? nil
                : NPaletteRich(
                    pieces: [NPaletteRich.Piece(text: text, ranges: item.folderRanges, dim: false)],
                    size: GMFontSize.small)
        }
        let small = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.small)
        let words = { (text: String?, font: NTypography.FontKey) in
            text.flatMap { $0.isEmpty ? nil : spec($0, font, .textFaint, nil) }
        }
        let italic = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.small, italic: true)
        reason = item.disabled ? words(item.reason, italic) : nil
        container = words(item.container.map { "in \($0)" }, small)
        detail = words(item.detail, small)
        let keysFont = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.compact)
        keys = item.keys.flatMap { $0.isEmpty ? nil : spec($0, keysFont, kbdTone, kbdLine) }
        self.item = item
        self.selected = selected
    }

    /// The title's color: a file's git state, else faint when disabled.
    var titleTone: GMColorToken {
        switch item.tone {
        case .modified?: .accent
        case .added?: .success
        case .conflict?, .deleted?: .danger
        case nil: item.disabled ? .textFaint : .text
        }
    }

    /// A `<kbd>`'s border box around `spec`: padding and border on both sides, at least `minimum` wide.
    @MainActor
    func kbdWidth(_ spec: NTextSpec, minimum: CGFloat = 0) -> CGFloat {
        max(minimum, spec.layout(width: nil).width + 2 * (GMSpace.s3 + Self.kbdBorder))
    }

    /// The shown parts in their order, each with its flex basis.
    @MainActor
    func items(end: CGFloat?) -> [Flex] {
        var list: [Flex] = []
        let fixed = { (part: Part, width: CGFloat?) in
            if let width {
                list.append(Flex(part: part, basis: width))
            }
        }
        let indent = CGFloat(max(0, item.depth)) * GMCommandPaletteTokens.indent
        fixed(.indent, indent > 0 ? indent : nil)
        switch lead {
        case .prefix(let spec)?: fixed(.lead, kbdWidth(spec, minimum: GMCommandPaletteTokens.prefixMinWidth))
        case .badge?: fixed(.lead, GMSymbolBadgeTokens.size)
        case .fileIcon?, .icon?: fixed(.lead, NIconSize.normal.points)
        case nil: break
        }
        list.append(Flex(part: .title, basis: 0, grows: true, shrinks: true))
        fixed(.check, item.checked ? NIconSize.medium.points : nil)
        for (part, spec) in [(Part.reason, reason), (.container, container)] {
            if let spec {
                list.append(Flex(part: part, basis: spec.layout(width: nil).width, shrinks: true))
            }
        }
        fixed(.dirty, item.dirty ? GMStatusDotTokens.smallSize : nil)
        if let detail {
            list.append(Flex(part: .detail, basis: detail.layout(width: nil).width, shrinks: true))
        }
        if folder != nil {
            list.append(Flex(part: .folder, basis: 0, grows: true, shrinks: true))
        }
        fixed(.keys, keys.map { kbdWidth($0) })
        fixed(.end, end)
        return list
    }

    /// The row's parts in `width` points, as CSS flex shares them: free room goes to the title and the folder in
    /// equal shares; missing room is taken from the reason, container and detail in proportion to their widths.
    @MainActor
    func slots(width: CGFloat, end: CGFloat?) -> [Part: Slot] {
        let list = items(end: end)
        let gap = GMSpace.s4
        let inner = width - 2 * GMCommandPaletteTokens.rowPaddingX
        let free = inner - CGFloat(max(0, list.count - 1)) * gap - list.reduce(0) { $0 + $1.basis }
        var sizes = list.map { $0.basis }
        if free > 0 {
            let growers = CGFloat(list.filter { $0.grows }.count)
            for (index, entry) in list.enumerated() where entry.grows {
                sizes[index] += free / growers
            }
        } else if free < 0 {
            let total = list.filter { $0.shrinks }.reduce(0) { $0 + $1.basis }
            for (index, entry) in list.enumerated() where entry.shrinks && total > 0 {
                sizes[index] = max(0, entry.basis + free * entry.basis / total)
            }
        }
        var slots: [Part: Slot] = [:]
        var x = GMCommandPaletteTokens.rowPaddingX
        for (index, entry) in list.enumerated() {
            slots[entry.part] = Slot(x: x, width: sizes[index])
            x += sizes[index] + gap
        }
        return slots
    }

    /// The row's width with every part at its own width.
    @MainActor
    func naturalWidth(end: CGFloat?) -> CGFloat {
        let list = items(end: end)
        let words = title.layout(width: nil).width + (folder?.layout(width: nil).width ?? 0)
        return 2 * GMCommandPaletteTokens.rowPaddingX + CGFloat(max(0, list.count - 1)) * GMSpace.s4
            + list.reduce(0) { $0 + $1.basis } + words
    }

    /// Works out the parts for a row `width` wide and keeps them, and the cut title and folder, for the drawing.
    @MainActor
    func place(width: CGFloat, end: CGFloat?) -> [Part: Slot] {
        let slots = slots(width: width, end: end)
        placed.slots = slots
        placed.title = slots[.title].map { title.layout(width: $0.width).line }
        placed.folder = slots[.folder].flatMap { slot in folder.map { $0.layout(width: slot.width) } }
        return slots
    }
}

/// Where the frame put a palette row, its parts and its cut lines.
final class NPaletteRowPlaced: @unchecked Sendable {
    var origin = CGPoint.zero
    var slots: [NPaletteRowLook.Part: NPaletteRowLook.Slot] = [:]
    var title: CTLine?
    var folder: (line: CTLine, width: CGFloat)?
}
