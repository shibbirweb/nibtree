import NibtreeTokens
import SwiftUI

/// One row of a command palette: an icon, file icon, symbol badge or help prefix, the title with its matches bold (and
/// a command's category, an outline's indent), then a check, a reason, a container, a dirty dot, a detail, the folder
/// and the shortcut: the Swift side of ui/web `PaletteRow` (docs/components/PaletteRow.md). One canvas draws all of it
/// but the `end` buttons, which show while the row is hovered or selected. `onPick` runs on a click (not when
/// disabled); read `NSEvent.modifierFlags` there for the web's click event.
public struct NPaletteRow<End: View>: View {
    private let look: NPaletteRowLook
    private let onHover: (() -> Void)?
    private let onPick: (() -> Void)?
    private let end: End
    @State private var hovering = false

    public init(
        item: NPaletteItem, selected: Bool = false, onHover: (() -> Void)? = nil, onPick: (() -> Void)? = nil,
        @ViewBuilder end: () -> End
    ) {
        look = NPaletteRowLook(item: item, selected: selected)
        self.onHover = onHover
        self.onPick = onPick
        self.end = end()
    }

    public var body: some View {
        let (look, hot) = (look, hovering)
        NPaletteRowFrame(look: look) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    context.withCGContext { cg in
                        look.draw(size: size, palette: palette, scale: scale, in: cg)
                    }
                }
            }
            end.opacity(hot || look.selected ? 1 : 0)
        }
        .contentShape(Rectangle())
        .onHover { inside in
            hovering = inside
            if let help = look.item.help {
                if inside {
                    NHoverHelpHost.show(help)
                } else {
                    NHoverHelpHost.hide(help)
                }
            }
            if inside, !look.item.disabled {
                onHover?()
            }
        }
        .onTapGesture {
            if !look.item.disabled {
                onPick?()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel([look.item.category, look.item.title].compactMap { $0 }.joined(separator: ": "))
        .accessibilityAddTraits(look.selected ? [.isButton, .isSelected] : .isButton)
    }
}

extension NPaletteRow where End == EmptyView {
    public init(
        item: NPaletteItem, selected: Bool = false, onHover: (() -> Void)? = nil, onPick: (() -> Void)? = nil
    ) {
        self.init(item: item, selected: selected, onHover: onHover, onPick: onPick) { EmptyView() }
    }
}

/// As wide as offered (a palette's list), the token height; the canvas fills it and the `end` buttons go where the
/// row's flex layout puts them.
private struct NPaletteRowFrame: Layout {
    let look: NPaletteRowLook

    /// The `end` buttons' size; none when the row has none (an empty view may still count as a subview).
    private func endSize(_ subviews: Subviews) -> CGSize? {
        subviews.dropFirst().first.map { $0.sizeThatFits(.unspecified) }.flatMap { $0.width > 0 ? $0 : nil }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        if let width = proposal.width, width.isFinite {
            return CGSize(width: width, height: GMCommandPaletteTokens.rowHeight)
        }
        let end = endSize(subviews)?.width
        let natural = MainActor.assumeIsolated { look.naturalWidth(end: end) }
        return CGSize(width: natural, height: GMCommandPaletteTokens.rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let endView = subviews.dropFirst().first
        let endBox = endSize(subviews)
        let slots = MainActor.assumeIsolated { look.place(width: bounds.width, end: endBox?.width) }
        look.placed.origin = bounds.origin
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        if let endView, let endBox, let slot = slots[.end] {
            endView.place(
                at: CGPoint(x: bounds.minX + slot.x, y: bounds.midY), anchor: .leading,
                proposal: ProposedViewSize(endBox))
        }
    }
}
