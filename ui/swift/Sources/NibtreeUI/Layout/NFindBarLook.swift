import NibtreeTokens
import SwiftUI

/// Everything a find bar shows, worked out once from its props as FindBar.svelte does. Where it goes is in
/// NFindBarGeometry.swift, the drawing in NFindBarPaint.swift.
struct NFindBarLook: Sendable {
    let query: String
    let replacement: String
    let counter: String
    let problem: String?
    let editable: Bool
    let replaceOpen: Bool
    /// The step and replace buttons can be used.
    let active: Bool
    /// The buttons that show only when the caller listens to them.
    let selectAll: Bool
    let exclude: Bool
    let titles: NFindBarTitles
    let font: NTypography.FontKey
    let line: NLineBox
    let placed = NFindBarPlaced()

    @MainActor
    init(
        query: String, replacement: String = "", counter: String = "", problem: String? = nil, editable: Bool = true,
        replaceOpen: Bool = false, active: Bool = false, selectAll: Bool = false, exclude: Bool = false,
        titles: NFindBarTitles = .init()
    ) {
        self.query = query
        self.replacement = replacement
        self.counter = counter
        self.problem = problem
        self.editable = editable
        self.replaceOpen = replaceOpen
        self.active = active
        self.selectAll = selectAll
        self.exclude = exclude
        self.titles = titles
        font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.small)
        line = NTextMetrics.lineBox(font, lineHeight: nil)
    }

    /// Every button, for VoiceOver, in the web's order.
    var buttons: [NFindBarPart] {
        var parts: [NFindBarPart] = editable ? [.showReplace] : []
        parts += [.previous, .next]
        parts += selectAll ? [.selectAll] : []
        parts.append(.close)
        if replaceOpen {
            parts += [.replace, .replaceAll]
            parts += exclude ? [.exclude] : []
        }
        return parts
    }

    func isEnabled(_ part: NFindBarPart) -> Bool {
        switch part {
        case .showReplace, .close, .field: true
        case .previous, .next, .selectAll, .replace, .replaceAll, .exclude: active
        }
    }

    /// The button's icon; the Replace row's buttons show their name.
    func icon(_ part: NFindBarPart) -> GMIconName? {
        switch part {
        case .showReplace: replaceOpen ? .chevronDown : .chevronRight
        case .previous: .arrowUp
        case .next: .arrowDown
        case .selectAll: .carets
        case .close: .x
        case .replace, .replaceAll, .exclude, .field: nil
        }
    }

    /// The part's VoiceOver name, and a field's placeholder.
    func name(_ part: NFindBarPart) -> String {
        switch part {
        case .showReplace: replaceOpen ? "Hide Replace Field" : "Show Replace Field"
        case .previous: "Previous Occurrence"
        case .next: "Next Occurrence"
        case .selectAll: "Select All Occurrences"
        case .close: "Close"
        case .replace, .field(.replace): "Replace"
        case .replaceAll: "Replace All"
        case .exclude: "Exclude"
        case .field(.find): "Find"
        }
    }

    /// The part's tooltip: a field has one only for its problem.
    func title(_ part: NFindBarPart) -> String? {
        switch part {
        case .showReplace: replaceOpen ? name(part) : titles.showReplace ?? name(part)
        case .previous: titles.previous ?? name(part)
        case .next: titles.next ?? name(part)
        case .selectAll: titles.selectAll ?? name(part)
        case .close: titles.close ?? name(part)
        case .replace: titles.replace ?? name(part)
        case .replaceAll: titles.replaceAll ?? name(part)
        case .exclude: titles.exclude ?? "Exclude: skip this match and go to the next"
        case .field(.find): problem
        case .field(.replace): nil
        }
    }

    func text(_ field: NFindField) -> String { field == .find ? query : replacement }
}

/// Where the bar landed, for its drawing and for the pointer.
final class NFindBarPlaced: @unchecked Sendable {
    /// Where the bar's layout placed it, fractions kept.
    var origin = CGPoint.zero
    var geometry: NFindBarGeometry?
}

/// Which part of a find bar a subview is.
enum NFindBarSlot: LayoutValueKey {
    case face, toggles
    /// A field at rest covers its box, for the keyboard; one being edited sits in its text's place.
    case rest(NFindField)
    case input(NFindField)
    static let defaultValue = NFindBarSlot.face
}

/// The bar's size (the width on offer and one or two rows) and its parts: the drawing under all of it, the toggles at
/// the find field's end and the fields.
struct NFindBarFrame: Layout {
    let look: NFindBarLook

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offer = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let width = offer ?? MainActor.assumeIsolated { look.naturalWidth }
        return CGSize(width: width, height: look.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        look.placed.origin = bounds.origin
        let geometry = MainActor.assumeIsolated { look.geometry(width: bounds.width) }
        for subview in subviews {
            switch subview[NFindBarSlot.self] {
            case .face:
                subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
            case .toggles:
                let spot = CGPoint(x: bounds.minX + geometry.togglesLeft, y: bounds.minY + geometry.find.midY)
                subview.place(at: spot, anchor: .leading, proposal: .unspecified)
            case .rest(let field):
                let box = geometry.pointerBox(field)
                subview.place(
                    at: CGPoint(x: bounds.minX + box.minX, y: bounds.minY + box.minY), anchor: .topLeading,
                    proposal: ProposedViewSize(box.size))
            case .input(let field):
                let box = geometry.textBox(field)
                subview.place(
                    at: CGPoint(x: bounds.minX + box.minX, y: bounds.minY + box.midY), anchor: .leading,
                    proposal: ProposedViewSize(width: box.width, height: nil))
            }
        }
    }
}
