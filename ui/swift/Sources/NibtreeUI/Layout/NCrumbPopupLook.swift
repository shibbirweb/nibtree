import NibtreeTokens
import SwiftUI

/// A crumb popup's sizes and words, from CrumbPopup.svelte's rules. Every row has the same height, so all places come
/// from arithmetic: nothing is measured before it is drawn.
struct NCrumbPopupLook: Sendable {
    /// The popup's `1px solid` border, and the line under the field.
    nonisolated static let border: CGFloat = NPopupBox.border
    /// WebKit's own `padding: 1px` on a text field, which CrumbPopup.svelte leaves.
    nonisolated static let inputPadding: CGFloat = 1.0
    /// What WebKit keeps free for the caret after a text field's words.
    nonisolated static let caretRoom: CGFloat = 2
    nonisolated static let magnifier: CGFloat = NIconSize.medium.points
    nonisolated static let chevron: CGFloat = NIconSize.small.points
    /// From the popup's edge to its rows.
    nonisolated static let rowInset: CGFloat = border + GMCrumbPopupTokens.listPadding
    /// The list's top in the popup.
    nonisolated static let listTop: CGFloat = border + GMCrumbPopupTokens.fieldHeight
    /// Where the field's text starts.
    nonisolated static let textLeft: CGFloat =
        border + GMCrumbPopupTokens.fieldPaddingX + magnifier + GMCrumbPopupTokens.gap + inputPadding
    nonisolated static let textRight: CGFloat = border + GMCrumbPopupTokens.fieldPaddingX + inputPadding

    let entries: [NCrumbEntry]
    let placeholder: String
    /// The lines after the entries: the message when there are none, then the note.
    let words: [NTextSpec]
    let font: NTypography.FontKey
    let line: NLineBox
    let placed = NCrumbPopupPlaced()

    @MainActor
    init(entries: [NCrumbEntry], placeholder: String, message: String, error: Bool, note: String) {
        let font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.codeSmall)
        let line = NTextMetrics.lineBox(font, lineHeight: nil)
        let spec = { (text: String, tone: GMColorToken) in
            NTextSpec(
                text: text, font: font, kerning: 0, tabular: false, truncate: false, line: line, tone: tone,
                strike: false)
        }
        var words: [NTextSpec] = []
        if entries.isEmpty, !message.isEmpty {
            words.append(spec(message, error ? .danger : .textFaint))
        }
        if !note.isEmpty {
            words.append(spec(note, .textFaint))
        }
        self.entries = entries
        self.placeholder = placeholder
        self.words = words
        self.font = font
        self.line = line
    }

    /// The list's height with every row, its padding included.
    private var listHeight: CGFloat {
        CGFloat(entries.count + words.count) * GMCrumbPopupTokens.rowHeight + 2 * GMCrumbPopupTokens.listPadding
    }

    /// The most the list takes in a popup of `most` points: `max-height` on the web's `.list`.
    private func listCap(_ most: CGFloat?) -> CGFloat {
        most.map { max(0, $0 - GMCrumbPopupTokens.fieldHeight) } ?? .infinity
    }

    func scrolls(most: CGFloat?) -> Bool { listHeight > listCap(most) }

    /// The whole popup's height, border included.
    func height(most: CGFloat?) -> CGFloat {
        Self.listTop + min(listHeight, listCap(most)) + Self.border
    }

    /// The entry at a point from the popup's top left, while its rows do not scroll.
    func row(at spot: CGPoint) -> Int? {
        let y = spot.y - Self.listTop - GMCrumbPopupTokens.listPadding
        guard y >= 0, spot.x >= Self.rowInset, spot.x < placed.width - Self.rowInset else {
            return nil
        }
        let index = Int(y / GMCrumbPopupTokens.rowHeight)
        return index < entries.count ? index : nil
    }

    /// Where a row's name starts, and its width, in a row `width` wide.
    static func name(width: CGFloat, folder: Bool) -> (x: CGFloat, width: CGFloat) {
        let x = GMCrumbPopupTokens.rowPaddingX + GMCrumbPopupTokens.iconWidth + GMCrumbPopupTokens.gap
        let end = GMCrumbPopupTokens.rowPaddingX + (folder ? GMCrumbPopupTokens.gap + chevron : 0)
        return (x, max(0, width - x - end))
    }

    @MainActor
    func name(_ entry: NCrumbEntry) -> NPaletteRich {
        NPaletteRich(
            pieces: [NPaletteRich.Piece(text: entry.name, ranges: entry.ranges, dim: false)], size: font.size)
    }

    /// The width with nothing on offer: the widest row's or line's, or the field's.
    @MainActor
    var naturalWidth: CGFloat {
        let rows = entries.map { entry in
            // What a row 0 points wide lacks around its name.
            let ends = GMCrumbPopupTokens.rowPaddingX + (entry.folder ? GMCrumbPopupTokens.gap + Self.chevron : 0)
            return Self.name(width: 0, folder: entry.folder).x + name(entry).layout(width: nil).width + ends
        }
        let lines = words.map { $0.layout(width: nil).width + 2 * GMCrumbPopupTokens.rowPaddingX }
        let field = Self.textLeft + NInputLook.fieldWidth(font) + Self.textRight
        return max(field, (rows + lines).max().map { $0 + 2 * Self.rowInset } ?? 0)
    }
}

/// Where the popup was placed, fractions kept, and how wide it is.
final class NCrumbPopupPlaced: @unchecked Sendable {
    var origin = CGPoint.zero
    var width: CGFloat = 0
}

/// Which part of a crumb popup a subview is.
enum NCrumbPopupPart: LayoutValueKey {
    case face, field, list

    static let defaultValue = NCrumbPopupPart.face
}

/// The popup's box: as wide as offered, as high as its rows up to `most`. The face reaches past it by the shadow; the
/// text field lies on the face's text and the scrolling list, if there is one, under the field.
struct NCrumbPopupFrame: Layout {
    let look: NCrumbPopupLook
    let most: CGFloat?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offer = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let width = offer ?? MainActor.assumeIsolated { look.naturalWidth }
        return CGSize(width: width, height: look.height(most: most))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        look.placed.origin = bounds.origin
        look.placed.width = bounds.width
        let border = NCrumbPopupLook.border
        for subview in subviews {
            switch subview[NCrumbPopupPart.self] {
            case .face:
                let reach = NPopupBox.reach
                subview.place(
                    at: CGPoint(x: bounds.minX - reach, y: bounds.minY - reach), anchor: .topLeading,
                    proposal: ProposedViewSize(width: bounds.width + 2 * reach, height: bounds.height + 2 * reach))
            case .field:
                let (left, right) = (NCrumbPopupLook.textLeft, NCrumbPopupLook.textRight)
                let middle = border + (GMCrumbPopupTokens.fieldHeight - border) / 2
                subview.place(
                    at: CGPoint(x: bounds.minX + left, y: bounds.minY + middle), anchor: .leading,
                    proposal: ProposedViewSize(width: max(0, bounds.width - left - right), height: nil))
            case .list:
                let top = NCrumbPopupLook.listTop
                subview.place(
                    at: CGPoint(x: bounds.minX + border, y: bounds.minY + top), anchor: .topLeading,
                    proposal: ProposedViewSize(
                        width: max(0, bounds.width - 2 * border), height: max(0, bounds.height - top - border)))
            }
        }
    }
}
