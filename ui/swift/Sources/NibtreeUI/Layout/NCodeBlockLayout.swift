import NibtreeTokens
import SwiftUI

/// The block's background and border, and its text while nothing else shows it, in one canvas.
struct NCodeBlockFace: View {
    let look: NCodeBlockLook
    let words: Bool

    var body: some View {
        let (look, words) = (look, words)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    look.drawBox(size: size, palette: palette, in: cg)
                    if words {
                        look.drawWords(size: size, palette: palette, scale: scale, in: cg)
                    }
                }
            }
        }
    }
}

/// The block's room: its look's size, the face over all of it, and the page or its scroll view inside the border.
/// `overflow` hears when the text does not fit; nil once it scrolls.
struct NCodeBlockFrame: Layout {
    let look: NCodeBlockLook
    let overflow: NOptionListOverflow?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return MainActor.assumeIsolated { look.boxSize(width: width) }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (border, padding) = (look.border, look.padding)
        let inside = CGRect(
            x: bounds.minX + border.leading, y: bounds.minY + border.top,
            width: max(0, bounds.width - border.leading - border.trailing),
            height: max(0, bounds.height - border.top - border.bottom))
        look.state.origin = bounds.origin
        look.state.viewport = inside.size
        look.state.room = inside.width - padding.leading - padding.trailing
        if let overflow, MainActor.assumeIsolated({ look.overflows(bounds.size) }) {
            overflow.report()
        }
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        if subviews.count > 1 {
            subviews[1].place(at: inside.origin, anchor: .topLeading, proposal: ProposedViewSize(inside.size))
        }
    }
}

/// The words as a view of their own: once they scroll, or can be selected.
struct NCodeBlockContent: View {
    let look: NCodeBlockLook
    let scrolls: Bool
    let live: Bool

    var body: some View {
        if scrolls {
            ScrollView(look.axes) {
                NCodeBlockPage(look: look, live: live)
            }
            .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
            .defaultScrollAnchor(.topLeading)
        } else {
            NCodeBlockPage(look: look, live: true)
        }
    }
}

/// The text inside its padding, which scrolls with it as on the web: drawn, or selectable once `live`.
struct NCodeBlockPage: View {
    let look: NCodeBlockLook
    let live: Bool

    var body: some View {
        let look = look
        NCodeBlockPageFrame(look: look, live: live) {
            if live {
                NCodeBlockText(look: look)
            } else {
                Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
                    MainActor.assumeIsolated {
                        let color = context.environment.nibtreePalette.cgColor(look.tone)
                        let scale = max(1, context.environment.displayScale)
                        context.withCGContext { cg in
                            NTextEngine.draw(
                                look.words(room: look.state.room), line: look.line, color: color, strike: nil,
                                scale: scale, in: cg)
                        }
                    }
                }
            }
        }
    }
}

/// The page's size, never less than the box it scrolls in, so short text stays in the top left corner.
private struct NCodeBlockPageFrame: Layout {
    let look: NCodeBlockLook
    let live: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let viewport = look.state.viewport
        let page = MainActor.assumeIsolated { look.pageSize(width: viewport.width) }
        return CGSize(
            width: look.wraps ? viewport.width : max(page.width, viewport.width),
            height: max(page.height, viewport.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let padding = look.padding
        let words = MainActor.assumeIsolated { look.words(room: look.state.room) }
        let size: ProposedViewSize
        if !live {
            size = ProposedViewSize(
                width: words.width.rounded(.up) + 1, height: CGFloat(words.lines.count) * look.line.height + 1)
        } else if words.lines.count > look.lines.count {
            size = ProposedViewSize(width: look.state.room, height: nil)
        } else {
            // No line wraps: its own width, as SwiftUI's rounded one could be a hair wider than the room.
            size = .unspecified
        }
        subviews.first?.place(
            at: CGPoint(x: bounds.minX + padding.leading, y: bounds.minY + padding.top), anchor: .topLeading,
            proposal: size)
    }
}

/// The text as SwiftUI's own, which can be selected, moved onto WebKit's line boxes like a selectable `NText`.
private struct NCodeBlockText: View {
    let look: NCodeBlockLook
    @Environment(\.nibtreePalette) private var palette

    var body: some View {
        let line = look.line
        Text(look.lines.joined(separator: "\n"))
            .font(NTypography.font(look.font))
            .foregroundStyle(palette.color(look.tone))
            .lineSpacing(max(0, line.between))
            .fixedSize(horizontal: false, vertical: true)
            .padding(EdgeInsets(top: line.top, leading: 0, bottom: line.bottom, trailing: 0))
            .textSelection(.enabled)
    }
}
