import NibtreeTokens
import SwiftUI

/// Everything a floating find bar shows and where it goes, worked out once from its props as FloatingFindBar.svelte
/// does. The drawing is in NFloatingFindBarPaint.swift. Places are from the bar's top left corner.
struct NFloatingFindBarLook: Sendable {
    /// The CSS `1px solid` border of the bar and of its field.
    nonisolated static let border: CGFloat = 1
    /// The web input's `placeholder`.
    nonisolated static let placeholder = "Find"

    let query: String
    let counter: String
    let problem: Bool
    let titles: NFloatingFindBarTitles
    let font: NTypography.FontKey
    let line: NLineBox
    let placed = NFloatingFindBarPlaced()

    @MainActor
    init(query: String, counter: String = "", problem: Bool = false, titles: NFloatingFindBarTitles = .init()) {
        self.query = query
        self.counter = counter
        self.problem = problem
        self.titles = titles
        font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.small)
        line = NTextMetrics.lineBox(font, lineHeight: nil)
    }

    func isEnabled(_ button: NFloatingFindBarButton) -> Bool { button == .close || !query.isEmpty }

    func icon(_ button: NFloatingFindBarButton) -> GMIconName {
        switch button {
        case .previous: .arrowUp
        case .next: .arrowDown
        case .close: .x
        }
    }

    func name(_ button: NFloatingFindBarButton) -> String {
        switch button {
        case .previous: "Previous Match"
        case .next: "Next Match"
        case .close: "Close"
        }
    }

    /// The button's tooltip.
    func title(_ button: NFloatingFindBarButton) -> String {
        switch button {
        case .previous: titles.previous ?? name(button)
        case .next: titles.next ?? name(button)
        case .close: titles.close ?? name(button)
        }
    }

    @MainActor
    func layout(_ words: String) -> NTextEngine.Layout {
        NTextEngine.layout(words, font: font, kerning: 0, tabular: false, truncate: false, width: nil)
    }

    /// From the field's left edge to its text: the border, the padding, the magnifier and the gap.
    static var textLeft: CGFloat {
        border + GMFloatingFindBarTokens.fieldPaddingLeft + NIconSize.medium.points + GMFloatingFindBarTokens.fieldGap
    }

    /// The bar in a view `room` wide: as wide as its parts, up to the room less the inset on both sides.
    @MainActor
    func geometry(room: CGFloat) -> NFloatingFindBarGeometry {
        typealias Tokens = GMFloatingFindBarTokens
        let (border, size) = (Self.border, Tokens.buttonSize)
        let buttons = NFloatingFindBarButton.allCases
        let ends = border + Tokens.paddingX
        let fixed = 2 * ends + CGFloat(buttons.count + 1) * Tokens.gap + CGFloat(buttons.count) * size
        let fieldEdges = 2 * border + Tokens.fieldPaddingLeft + Tokens.fieldPaddingRight
        let words = counter.isEmpty ? 0 : layout(counter).width
        let most = max(2 * ends, room - 2 * Tokens.right)
        let widths = NFloatingFindBarLogic.widths(
            .init(base: Tokens.fieldWidth, edges: fieldEdges, least: fieldEdges),
            .init(base: words + 2 * GMSpace.s3, edges: 2 * GMSpace.s3, least: Tokens.counterMinWidth),
            in: most - fixed)
        let width = min(most, fixed + widths.first + widths.second)

        let inside = max(Tokens.fieldHeight, size, counter.isEmpty ? 0 : line.height)
        let top = border + Tokens.paddingY
        let field = CGRect(
            x: ends, y: top + (inside - Tokens.fieldHeight) / 2, width: widths.first, height: Tokens.fieldHeight)
        let textLeft = field.minX + Self.textLeft
        // In a field too narrow for them the toggles run past its end, as they do not shrink.
        let togglesLeft = max(
            textLeft + Tokens.fieldGap,
            field.maxX - border - Tokens.fieldPaddingRight - NFindBarLook.togglesWidth)
        let counterLeft = field.maxX + Tokens.gap
        let firstButton = counterLeft + widths.second + Tokens.gap
        return NFloatingFindBarGeometry(
            size: CGSize(width: width, height: inside + 2 * top), field: field,
            text: CGRect(
                x: textLeft, y: field.minY, width: togglesLeft - Tokens.fieldGap - textLeft, height: field.height),
            togglesLeft: togglesLeft, counterLeft: counterLeft + GMSpace.s3,
            buttons: buttons.indices.map { index in
                CGRect(
                    x: firstButton + CGFloat(index) * (size + Tokens.gap), y: top + (inside - size) / 2, width: size,
                    height: size)
            })
    }
}

/// Where a floating find bar's parts are, from its top left corner.
struct NFloatingFindBarGeometry: Sendable {
    let size: CGSize
    let field: CGRect
    /// The field's text: after the magnifier and before the toggles.
    let text: CGRect
    let togglesLeft: CGFloat
    /// Where the counter's words start.
    let counterLeft: CGFloat
    /// The buttons' boxes, in the order of `NFloatingFindBarButton.allCases`.
    let buttons: [CGRect]

    /// The part of the field that starts editing: all but the toggles.
    var pointerBox: CGRect {
        CGRect(x: field.minX, y: field.minY, width: togglesLeft - field.minX, height: field.height)
    }

    func button(at spot: CGPoint) -> NFloatingFindBarButton? {
        zip(NFloatingFindBarButton.allCases, buttons).first { $0.1.contains(spot) }?.0
    }
}

/// Where the bar landed, for its drawing and for the pointer.
final class NFloatingFindBarPlaced: @unchecked Sendable {
    /// Where the bar's layout placed it, fractions kept.
    var origin = CGPoint.zero
    var geometry: NFloatingFindBarGeometry?
}

/// Which part of a floating find bar a subview is.
enum NFloatingFindBarSlot: LayoutValueKey {
    case face, toggles
    /// The field's box, for presses and the keyboard, and its text field in the text's place once it was used.
    case rest, input

    static let defaultValue = NFloatingFindBarSlot.face
}

/// The whole room on offer, with the bar in its top right corner, inset by the tokens. The face reaches past the bar
/// by the shadow.
struct NFloatingFindBarFrame: Layout {
    let look: NFloatingFindBarLook

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let geometry = MainActor.assumeIsolated { look.geometry(room: bounds.width) }
        let corner = CGPoint(
            x: bounds.maxX - GMFloatingFindBarTokens.right - geometry.size.width,
            y: bounds.minY + GMFloatingFindBarTokens.top)
        look.placed.origin = corner
        look.placed.geometry = geometry
        for subview in subviews {
            switch subview[NFloatingFindBarSlot.self] {
            case .face:
                let reach = NPopupBox.reach
                subview.place(
                    at: CGPoint(x: corner.x - reach, y: corner.y - reach), anchor: .topLeading,
                    proposal: ProposedViewSize(
                        width: geometry.size.width + 2 * reach, height: geometry.size.height + 2 * reach))
            case .toggles:
                subview.place(
                    at: CGPoint(x: corner.x + geometry.togglesLeft, y: corner.y + geometry.field.midY),
                    anchor: .leading, proposal: .unspecified)
            case .rest:
                let box = geometry.pointerBox
                subview.place(
                    at: CGPoint(x: corner.x + box.minX, y: corner.y + box.minY), anchor: .topLeading,
                    proposal: ProposedViewSize(box.size))
            case .input:
                let box = geometry.text
                subview.place(
                    at: CGPoint(x: corner.x + box.minX, y: corner.y + box.minY), anchor: .topLeading,
                    proposal: ProposedViewSize(box.size))
            }
        }
    }
}
