import NibtreeTokens
import SwiftUI

/// Where a find bar's parts are in a width, from FindBar.svelte's grid: the chevron, the find field, the counter with
/// its buttons, and close; the Replace field and its buttons under them.
struct NFindBarGeometry: Sendable {
    struct Button: Sendable {
        let part: NFindBarPart
        let box: CGRect
    }

    /// The CSS `1px solid` border of a field.
    static let border: CGFloat = 1

    let width: CGFloat
    let find: CGRect
    let replace: CGRect
    /// Where the counter's words start; nil in a bar too narrow for them.
    let counterLeft: CGFloat?
    /// The toggles' left edge, in the find field.
    let togglesLeft: CGFloat
    let buttons: [Button]

    func box(_ field: NFindField) -> CGRect { field == .find ? find : replace }

    /// The field's text: inside the border and padding, after the magnifier and before the toggles.
    func textBox(_ field: NFindField) -> CGRect {
        let box = box(field)
        let left = box.minX + Self.textLeft(field)
        var right = box.maxX - Self.border - GMSpace.s1
        if field == .find {
            right = togglesLeft - GMSpace.s2
        }
        return CGRect(x: left, y: box.minY, width: max(0, right - left), height: box.height)
    }

    /// From the field's left edge to its text: the border, the padding and the magnifier.
    static func textLeft(_ field: NFindField) -> CGFloat {
        border + GMSpace.s3 + (field == .find ? NIconSize.medium.points + GMSpace.s2 : 0)
    }

    /// The part of the field that starts editing: all but the toggles.
    func pointerBox(_ field: NFindField) -> CGRect {
        let box = box(field)
        let right = field == .find ? togglesLeft : box.maxX
        return CGRect(x: box.minX, y: box.minY, width: max(0, right - box.minX), height: box.height)
    }
}

extension NFindBarLook {
    /// FindBar.svelte's `gap: 1px` between the counter and the buttons.
    nonisolated static let toolGap: CGFloat = 1
    /// The bar's `border-bottom`.
    nonisolated static let bottomEdge: CGFloat = 1

    /// The compact toggles' width: the same in every bar.
    @MainActor static let togglesWidth: CGFloat = {
        let last = NSearchTogglesLook(compact: true, on: [false, false, false]).frames.last
        return last.map { $0.x + $0.width } ?? 0
    }()

    private static var rowHeight: CGFloat { max(GMFindBarTokens.fieldHeight, GMFindBarTokens.buttonSize) }

    var height: CGFloat {
        let rows = replaceOpen ? 2 * Self.rowHeight + GMFindBarTokens.rowGap : Self.rowHeight
        return rows + 2 * GMFindBarTokens.paddingY + Self.bottomEdge
    }

    /// The width with nothing on offer: the find field at its widest.
    @MainActor
    var naturalWidth: CGFloat {
        fixedWidth + GMFindBarTokens.fieldMaxWidth + tools(counterMin: GMFindBarTokens.counterMinWidth, all: true).width
    }

    /// The chevron's column. Without a chevron it is empty but keeps its gap.
    private var firstColumn: CGFloat { editable ? GMFindBarTokens.buttonSize : 0 }

    /// The paddings, the three gaps, and the chevron's and close's columns.
    private var fixedWidth: CGFloat {
        GMSpace.s2 + GMSpace.s3 + firstColumn + GMFindBarTokens.buttonSize + 3 * GMSpace.s3
    }

    @MainActor
    func width(of words: String) -> CGFloat {
        words.isEmpty ? 0 : layout(words).width
    }

    @MainActor
    func layout(_ words: String) -> NTextEngine.Layout {
        NTextEngine.layout(words, font: font, kerning: 0, tabular: false, truncate: false, width: nil)
    }

    /// The counter and the buttons after it: each button's left edge from the counter's, and the width of it all. No
    /// `counterMin` leaves the counter out, and `all` keeps the least used button.
    @MainActor
    private func tools(counterMin: CGFloat?, all: Bool) -> (lefts: [(NFindBarPart, CGFloat)], width: CGFloat) {
        var left: CGFloat = 0
        if let counterMin {
            left = max(counterMin, GMSpace.s1 + width(of: counter) + GMSpace.s3) + Self.toolGap
        }
        let parts: [NFindBarPart] = [.previous, .next] + (selectAll && all ? [.selectAll] : [])
        let lefts = parts.enumerated().map { index, part in
            (part, left + CGFloat(index) * (GMFindBarTokens.buttonSize + Self.toolGap))
        }
        let end = left + CGFloat(parts.count) * (GMFindBarTokens.buttonSize + Self.toolGap) - Self.toolGap
        return (lefts, end)
    }

    /// The parts in `width`. The field takes what the counter and its buttons leave, between its least and its most.
    /// The Replace row's buttons do not widen their column, as CSS has it for an item over a flexible column.
    @MainActor
    func geometry(width: CGFloat) -> NFindBarGeometry {
        if let kept = placed.geometry, kept.width == width {
            return kept
        }
        let narrow = width <= GMFindBarTokens.compactBelow
        let shrink = width <= GMFindBarTokens.shrinkBelow
        let tiny = width <= GMFindBarTokens.tinyBelow
        let size = GMFindBarTokens.buttonSize
        let tools = tools(counterMin: tiny ? nil : shrink ? 0 : GMFindBarTokens.counterMinWidth, all: !narrow)
        let room = width - fixedWidth
        let least = tiny ? GMFindBarTokens.tinyFieldMinWidth : GMFindBarTokens.fieldMinWidth
        let fieldWidth = min(max(room - tools.width, least), GMFindBarTokens.fieldMaxWidth)
        let fieldLeft = GMSpace.s2 + firstColumn + GMSpace.s3
        let toolsLeft = fieldLeft + fieldWidth + GMSpace.s3
        let closeLeft = toolsLeft + max(tools.width, room - fieldWidth) + GMSpace.s3
        let top = GMFindBarTokens.paddingY
        let second = top + Self.rowHeight + GMFindBarTokens.rowGap
        let buttonDrop = (Self.rowHeight - size) / 2
        let fieldDrop = (Self.rowHeight - GMFindBarTokens.fieldHeight) / 2

        func square(_ part: NFindBarPart, _ left: CGFloat) -> NFindBarGeometry.Button {
            .init(part: part, box: CGRect(x: left, y: top + buttonDrop, width: size, height: size))
        }
        var buttons = editable ? [square(.showReplace, GMSpace.s2)] : []
        buttons += tools.lefts.map { square($0.0, toolsLeft + $0.1) }
        buttons.append(square(.close, closeLeft))
        if replaceOpen {
            let padding = tiny ? GMFindBarTokens.tinyTextPaddingX : GMSpace.s3
            var left = toolsLeft
            let parts: [NFindBarPart] = exclude && !narrow ? [.replace, .replaceAll, .exclude] : [.replace, .replaceAll]
            for part in parts {
                let wide = max(size, self.width(of: name(part)) + 2 * padding)
                buttons.append(
                    .init(part: part, box: CGRect(x: left, y: second + buttonDrop, width: wide, height: size)))
                left += wide + GMSpace.s1
            }
        }
        let field = CGSize(width: fieldWidth, height: GMFindBarTokens.fieldHeight)
        let geometry = NFindBarGeometry(
            width: width, find: CGRect(origin: CGPoint(x: fieldLeft, y: top + fieldDrop), size: field),
            replace: CGRect(origin: CGPoint(x: fieldLeft, y: second + fieldDrop), size: field),
            counterLeft: tiny ? nil : toolsLeft + GMSpace.s1,
            togglesLeft: fieldLeft + fieldWidth - NFindBarGeometry.border - GMSpace.s1 - Self.togglesWidth,
            buttons: buttons)
        placed.geometry = geometry
        return geometry
    }

    /// The button or field at `spot`; nil on the toggles, which have their own clicks and tooltips.
    @MainActor
    func part(at spot: CGPoint) -> NFindBarPart? {
        guard let geometry = placed.geometry else {
            return nil
        }
        if let button = geometry.buttons.first(where: { $0.box.contains(spot) }) {
            return button.part
        }
        let fields: [NFindField] = replaceOpen ? [.find, .replace] : [.find]
        return fields.first { geometry.pointerBox($0).contains(spot) }.map { .field($0) }
    }
}
