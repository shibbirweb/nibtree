import NibtreeTokens
import SwiftUI

/// The rows of a table without a lead or cells of its own, in one canvas: their colors and their words. It alone
/// watches which of them the pointer is over. VoiceOver reads each row as its words.
struct NDataTableRun: View {
    let look: NDataTableLook
    /// Each row's words, one per column.
    let texts: [[String]]
    let selected: Set<Int>
    @State private var hovered: Int?

    var body: some View {
        let (look, texts, selected, hovered) = (look, texts, selected, hovered)
        let placed = NTablePlaced()
        NDataRunLayout(placed: placed) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    let chosen: GMColorToken = context.environment.nibtreeListActive ? .selected : .selectedInactive
                    let row = CGSize(width: size.width, height: look.rowHeight)
                    context.withCGContext { cg in
                        for (index, words) in texts.enumerated() {
                            cg.saveGState()
                            cg.translateBy(x: 0, y: CGFloat(index) * row.height)
                            look.drawRow(
                                words, fill: selected.contains(index) ? chosen : hovered == index ? .hover : .panel,
                                strong: false, size: row, origin: placed.origin, palette: palette, scale: scale,
                                in: cg)
                            cg.restoreGState()
                        }
                    }
                }
            }
        }
        .onContinuousHover { phase in
            var next: Int?
            if case .active(let spot) = phase {
                next = Int(spot.y / look.rowHeight)
            }
            if next != self.hovered {
                self.hovered = next
            }
        }
        .accessibilityRepresentation {
            VStack {
                ForEach(texts.indices, id: \.self) { index in
                    Text(texts[index].filter { !$0.isEmpty }.joined(separator: ", "))
                        .accessibilityAddTraits(selected.contains(index) ? .isSelected : [])
                }
            }
        }
    }
}

/// The canvas over all of the rows' box.
private struct NDataRunLayout: Layout {
    let placed: NTablePlaced

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        placed.origin = bounds.origin
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}

/// One row: its color and plain words in a canvas, with its lead and its cells' views on top. It alone watches whether
/// the pointer is over it.
struct NDataTableRow<Lead: View, Cells: View>: View {
    let look: NDataTableLook
    /// Each column's words, or none when `cells` draws them.
    let texts: [String]
    let strong: Bool
    let selected: Bool
    let lead: Lead
    let cells: Cells
    @State private var hovering = false

    init(
        look: NDataTableLook, texts: [String], strong: Bool, selected: Bool, @ViewBuilder lead: () -> Lead,
        @ViewBuilder cells: () -> Cells
    ) {
        self.look = look
        self.texts = texts
        self.strong = strong
        self.selected = selected
        self.lead = lead()
        self.cells = cells()
    }

    var body: some View {
        let (look, texts, strong, selected, hovering) = (look, texts, strong, selected, hovering)
        let placed = NTablePlaced()
        let row = NDataRowLayout(look: look, placed: placed) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    let chosen: GMColorToken = context.environment.nibtreeListActive ? .selected : .selectedInactive
                    context.withCGContext { cg in
                        look.drawRow(
                            texts, fill: selected ? chosen : hovering ? .hover : .panel, strong: strong, size: size,
                            origin: placed.origin, palette: palette, scale: scale, in: cg)
                    }
                }
            }
            .layoutValue(key: NDataPart.self, value: .face)
            lead
            cells
        }
        .onHover { self.hovering = $0 }
        let spoken = NDataRowSpoken(texts: texts, selected: selected)
        // Plain words have nothing inside that needs the row's color.
        if look.leads || texts.isEmpty {
            row.modifier(NDataRowColor(selected: selected, hovering: hovering)).modifier(spoken)
        } else {
            row.modifier(spoken)
        }
    }
}

/// Tells the views in a row its color (the web's `--row-bg`), which ref labels mix into theirs.
private struct NDataRowColor: ViewModifier {
    let selected: Bool
    let hovering: Bool
    @Environment(\.nibtreeListActive) private var active

    func body(content: Content) -> some View {
        let chosen: GMColorToken = active ? .selected : .selectedInactive
        content.environment(\.nibtreeRowBackground, selected ? chosen : hovering ? .hover : .panel)
    }
}

/// A row reads as its cells' words, selected when chosen.
private struct NDataRowSpoken: ViewModifier {
    let texts: [String]
    let selected: Bool

    func body(content: Content) -> some View {
        if texts.isEmpty {
            content
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(selected ? .isSelected : [])
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(texts.filter { !$0.isEmpty }.joined(separator: ", "))
                .accessibilityAddTraits(selected ? .isSelected : [])
        }
    }
}
