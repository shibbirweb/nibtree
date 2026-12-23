import NibtreeTokens
import SwiftUI

/// A command palette's items under their section titles, or the message when there are none. Once they do not fit they
/// are in a scroll view that makes only those in view.
struct NCommandPaletteList<End: View>: View {
    let look: NCommandPaletteLook
    let items: [NPaletteItem]
    let highlighted: Int
    /// The room the palette floats in: its height limits the list's.
    let room: CGSize
    let watch: NCommandPaletteWatch
    /// The list is the popup's last part, so its rows stay inside the round corners.
    let rounded: Bool
    let onPick: (NPaletteItem) -> Void
    let onPoint: (Int) -> Void
    let end: (NPaletteItem) -> End

    var body: some View {
        if look.scrolls(in: room) {
            scroller.frame(height: look.listCap(in: room))
        } else {
            NCommandPaletteLook.listColumn { lines }
        }
    }

    @ViewBuilder
    private var lines: some View {
        if look.lines.isEmpty {
            NCommandPaletteWords(spec: look.message, alignment: .leading)
        } else {
            ForEach(look.lines) { line in
                switch line.kind {
                case .section(let title):
                    NCommandPaletteWords(spec: title, alignment: .trailing)
                case .item(let index):
                    row(index)
                }
            }
        }
    }

    private func row(_ index: Int) -> some View {
        let item = items[index]
        return NPaletteRow(
            item: item, selected: index == highlighted, onPick: { onPick(item) }, end: { end(item) }
        )
        .onContinuousHover { phase in
            if case .active = phase {
                onPoint(index)
            }
        }
    }

    private var scroller: some View {
        let (watch, highlighted) = (watch, highlighted)
        let rowId = items.indices.contains(highlighted) ? NCommandPaletteLook.rowId(items[highlighted]) : nil
        let radius = rounded ? look.radius - NCommandPaletteLook.border : 0
        return ScrollViewReader { proxy in
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) { lines }
                    .padding(GMCommandPaletteTokens.listPadding)
            }
            .onAppear {
                if let rowId {
                    proxy.scrollTo(rowId)
                }
            }
            .onChange(of: rowId) { _, next in
                if let next, watch.pointed != highlighted {
                    proxy.scrollTo(next)
                }
            }
        }
        .clipShape(
            UnevenRoundedRectangle(bottomLeadingRadius: radius, bottomTrailingRadius: radius, style: .circular))
    }
}
