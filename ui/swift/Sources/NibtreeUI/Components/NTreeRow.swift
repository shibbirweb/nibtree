import NibtreeTokens
import SwiftUI

/// One row of a tree: a chevron for a folder, an icon, the name (or the field that renames it), a decoration and dim
/// detail at the end: the Swift side of ui/web `TreeRow` (docs/components/TreeRow.md). The tree draws these from its
/// nodes and handles the events; use it alone only for a custom tree. `customIcon` and `detail` get the row's node
/// (`customIcon` also whether it is open); plain words in `detail` are an `NText` in the faint tone and small size, as
/// the web's snippet inherits. `focused` is the tree's focused row: selected, it takes the strong color while the
/// tree (an `NListRegion` with the tree role, or a list) has the keyboard.
///
/// One canvas draws all of it but `customIcon`, `detail` and the field. `onclick` reads `NSEvent.modifierFlags` for
/// the web's click event; the web's `oncontextmenu` is the caller's `.contextMenu` and its `onpointerdown` the
/// caller's drag gesture. `onrename` gets the trimmed name once, or nil for a cancel or an empty name.
public struct NTreeRow<Node: NTreeNode, CustomIcon: View, Detail: View>: View {
    private let look: NTreeRowLook
    private let label: String
    private let onclick: (() -> Void)?
    private let ondblclick: (() -> Void)?
    private let onrename: ((String?) -> Void)?
    private let detail: Detail
    private let customIcon: CustomIcon
    private let placed = NTreeRowPlaced()
    /// One state, as SwiftUI pays for each one in every row.
    @State private var pointer = NTreeRowPointer()

    public init(
        row: NTreeRowData<Node>, icon: GMIconName?, selected: Bool = false, focused: Bool = false,
        decoration: NTreeDecoration? = nil, renaming: Bool = false, dropTarget: Bool = false,
        onclick: (() -> Void)? = nil, ondblclick: (() -> Void)? = nil, onrename: ((String?) -> Void)? = nil,
        @ViewBuilder detail: (Node) -> Detail, @ViewBuilder customIcon: (Node, Bool) -> CustomIcon
    ) {
        look = NTreeRowLook(
            row: row, icon: icon, selected: selected, focused: focused, decoration: decoration, renaming: renaming,
            dropTarget: dropTarget)
        label = row.node.label
        self.onclick = onclick
        self.ondblclick = ondblclick
        self.onrename = onrename
        self.detail = detail(row.node)
        self.customIcon = customIcon(row.node, row.expanded)
    }

    public var body: some View {
        let (look, placed, hot) = (look, placed, pointer.inside)
        NTreeRowLayout(
            look: look, placed: placed, hasIcon: CustomIcon.self != EmptyView.self,
            hasDetail: Detail.self != EmptyView.self
        ) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    let strong = context.environment.nibtreeListFocused(in: .tree)
                    context.withCGContext { cg in
                        look.draw(
                            hovering: hot, strong: strong, placed: placed, size: size, palette: palette, scale: scale,
                            in: cg)
                    }
                }
            }
            // Without an `if`: an `EmptyView` is no view here, and every row would pay for the choice.
            customIcon
                .environment(\.nibtreeCurrentColor, look.iconTone)
                .environment(\.nibtreePictureShare, look.ignored ? NTreeRowLook.fadedShare : 1)
                .opacity(look.cut ? NTreeRowLook.fadedShare : 1)
                .layoutValue(key: NTreeRowPart.self, value: .icon)
            if look.renaming {
                NRenameField(
                    treeName: label, selected: NTreeModel.renameSelection(label, isFolder: look.isFolder),
                    onRename: { name in onrename?(name) }
                )
                .layoutValue(key: NTreeRowPart.self, value: .field)
            }
            detail
                .environment(\.nibtreeCurrentColor, .textFaint)
                .layoutValue(key: NTreeRowPart.self, value: .detail)
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in hover(phase) }
        .modifier(NRowTaps(single: press, double: pressTwice))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
        .accessibilityValue(spoken)
        .accessibilityAddTraits(look.selected ? [.isSelected, .isButton] : .isButton)
    }

    /// A folder's state, then what the badge means.
    private var spoken: String {
        let state = look.isFolder ? (look.expanded ? "Expanded" : "Collapsed") : nil
        let ignored = look.ignored ? NTreeRowLook.ignoredTitle : nil
        return [state, look.badgeTitle ?? ignored].compactMap { $0 }.joined(separator: ", ")
    }

    private var parts: NTreeRowLook.Parts {
        look.parts(width: placed.width, icon: placed.icon, detail: placed.detail)
    }

    private func hover(_ phase: HoverPhase) {
        var next: String?
        switch phase {
        case .active(let spot):
            if !pointer.inside {
                pointer.inside = true
            }
            next = look.help(at: spot.x, parts: parts)
        case .ended:
            pointer.inside = false
        }
        let help = pointer.help
        guard next != help.shown else {
            return
        }
        if let help = help.shown {
            NHoverHelpHost.hide(help)
        }
        if let next {
            NHoverHelpHost.show(next)
        }
        help.shown = next
    }

    /// A click in the rename field is the field's, as the web's stops there.
    private func press(_ spot: CGPoint) -> Bool {
        if look.renaming {
            let parts = parts
            if spot.x >= parts.name, spot.x <= parts.name + parts.nameWidth {
                return false
            }
        }
        onclick?()
        return true
    }

    /// While renaming, a double click picks a word in the field and must not open the row.
    private func pressTwice() {
        if !look.renaming {
            ondblclick?()
        }
    }
}

extension NTreeRow where CustomIcon == EmptyView, Detail == EmptyView {
    /// A row with a named icon and no detail.
    public init(
        row: NTreeRowData<Node>, icon: GMIconName?, selected: Bool = false, focused: Bool = false,
        decoration: NTreeDecoration? = nil, renaming: Bool = false, dropTarget: Bool = false,
        onclick: (() -> Void)? = nil, ondblclick: (() -> Void)? = nil, onrename: ((String?) -> Void)? = nil
    ) {
        self.init(
            row: row, icon: icon, selected: selected, focused: focused, decoration: decoration, renaming: renaming,
            dropTarget: dropTarget, onclick: onclick, ondblclick: ondblclick, onrename: onrename,
            detail: { _ in EmptyView() }, customIcon: { _, _ in EmptyView() })
    }
}

extension NTreeRow where CustomIcon == EmptyView {
    /// A row with a named icon and a detail.
    public init(
        row: NTreeRowData<Node>, icon: GMIconName?, selected: Bool = false, focused: Bool = false,
        decoration: NTreeDecoration? = nil, renaming: Bool = false, dropTarget: Bool = false,
        onclick: (() -> Void)? = nil, ondblclick: (() -> Void)? = nil, onrename: ((String?) -> Void)? = nil,
        @ViewBuilder detail: (Node) -> Detail
    ) {
        self.init(
            row: row, icon: icon, selected: selected, focused: focused, decoration: decoration, renaming: renaming,
            dropTarget: dropTarget, onclick: onclick, ondblclick: ondblclick, onrename: onrename, detail: detail,
            customIcon: { _, _ in EmptyView() })
    }
}

extension NTreeRow where Detail == EmptyView {
    /// A row with the tree's own icon and no detail.
    public init(
        row: NTreeRowData<Node>, icon: GMIconName? = nil, selected: Bool = false, focused: Bool = false,
        decoration: NTreeDecoration? = nil, renaming: Bool = false, dropTarget: Bool = false,
        onclick: (() -> Void)? = nil, ondblclick: (() -> Void)? = nil, onrename: ((String?) -> Void)? = nil,
        @ViewBuilder customIcon: (Node, Bool) -> CustomIcon
    ) {
        self.init(
            row: row, icon: icon, selected: selected, focused: focused, decoration: decoration, renaming: renaming,
            dropTarget: dropTarget, onclick: onclick, ondblclick: ondblclick, onrename: onrename,
            detail: { _ in EmptyView() }, customIcon: customIcon)
    }
}

/// What the pointer does on a row.
private struct NTreeRowPointer {
    /// The tooltip on show, in a reference: a change draws nothing.
    final class Help {
        var shown: String?
    }

    var inside = false
    let help = Help()
}

/// Which of a row's views is which; the canvas is the `face`.
private enum NTreeRowPart: LayoutValueKey {
    static let defaultValue = Part.face

    enum Part {
        case face, icon, field, detail
    }
}

/// The row's size (the token height, the width on offer or its parts' natural width), the canvas filling it and the
/// other views where `NTreeRowLook.parts` puts them, centered on the row.
private struct NTreeRowLayout: Layout {
    let look: NTreeRowLook
    let placed: NTreeRowPlaced
    /// The tree draws its own icons, or details: such a part has its place in a row where it draws nothing too.
    let hasIcon, hasDetail: Bool

    /// The width of a part's views, which stand side by side; nil when the row has no such part.
    private func width(_ part: NTreeRowPart.Part, _ subviews: Subviews) -> CGFloat? {
        let views = subviews.filter { $0[NTreeRowPart.self] == part }
        let kept = (part == .icon && hasIcon) || (part == .detail && hasDetail)
        return views.isEmpty && !kept ? nil : views.reduce(0) { $0 + $1.sizeThatFits(.unspecified).width }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        if let width = proposal.width, width.isFinite {
            return CGSize(width: width, height: GMTreeTokens.rowHeight)
        }
        let (icon, detail, field) = (width(.icon, subviews), width(.detail, subviews), width(.field, subviews))
        let natural = MainActor.assumeIsolated { look.naturalWidth(icon: icon, detail: detail, field: field) }
        return CGSize(width: natural, height: GMTreeTokens.rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (icon, detail) = (width(.icon, subviews), width(.detail, subviews))
        placed.origin = bounds.origin
        placed.width = bounds.width
        placed.icon = icon
        placed.detail = detail
        guard subviews.count > 1 else {
            subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
            return
        }
        let parts = MainActor.assumeIsolated { look.parts(width: bounds.width, icon: icon, detail: detail) }
        var (iconLeft, detailLeft) = (parts.icon ?? 0, parts.detail ?? 0)
        for subview in subviews {
            let left: CGFloat
            var offer = ProposedViewSize.unspecified
            switch subview[NTreeRowPart.self] {
            case .face:
                subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
                continue
            case .icon:
                left = iconLeft
                iconLeft += subview.sizeThatFits(offer).width
            case .field:
                left = parts.name
                offer = ProposedViewSize(width: parts.nameWidth, height: nil)
            case .detail:
                left = detailLeft
                detailLeft += subview.sizeThatFits(offer).width
            }
            subview.place(at: CGPoint(x: bounds.minX + left, y: bounds.midY), anchor: .leading, proposal: offer)
        }
    }
}
