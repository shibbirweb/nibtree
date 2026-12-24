import NibtreeTokens
import SwiftUI

/// A command palette's items under their section titles. While they fit, each is a view of the popup's own layout; once
/// they do not, they are in a scroll view that makes only those in view.
@MainActor
struct NCommandPaletteList<End: View> {
    let look: NCommandPaletteLook
    let items: [NPaletteItem]
    let highlighted: Int
    let scrolls: Bool
    let watch: NCommandPaletteWatch
    /// The list is the popup's last part, so its rows stay inside the round corners.
    let rounded: Bool
    let onPick: (NPaletteItem) -> Void
    let onPoint: (Int) -> Void
    let end: (NPaletteItem) -> End

    @ViewBuilder
    var parts: some View {
        if scrolls {
            scroller.layoutValue(key: NCommandPalettePart.self, value: .scroller)
        } else {
            ForEach(look.lines) { line in
                switch line.kind {
                case .section(let title):
                    NTextCanvas(spec: title)
                        .accessibilityLabel(title.text)
                        .layoutValue(key: NCommandPalettePart.self, value: .section)
                case .item(let index):
                    row(index)
                        .layoutValue(key: NCommandPalettePart.self, value: .row)
                }
            }
        }
    }

    /// The same lines in the scroll view.
    private var lines: some View {
        ForEach(look.lines) { line in
            switch line.kind {
            case .section(let title):
                NCommandPaletteWords(spec: title)
            case .item(let index):
                row(index)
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
