import NibtreeTokens
import SwiftUI

/// The editor's background over the whole host, and the lines over the document while nothing scrolls, in one canvas.
struct NRichEditorHostFace: View {
    let look: NRichEditorHostLook
    let words: Bool

    var body: some View {
        let (look, words) = (look, words)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    cg.setFillColor(palette.cgColor(.editorBg))
                    cg.fill(CGRect(origin: .zero, size: size))
                    if words {
                        look.draw(width: size.width, palette: palette, scale: scale, in: cg)
                    }
                }
            }
        }
        .accessibilityLabel(look.spoken)
        .accessibilityHidden(!words || look.spoken.isEmpty)
    }
}

/// The lines over the document in a page that scrolls: they scroll with it.
struct NRichEditorHostWords: View {
    let look: NRichEditorHostLook

    var body: some View {
        let look = look
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    look.draw(width: size.width, palette: palette, scale: scale, in: cg)
                }
            }
        }
        .accessibilityLabel(look.spoken)
        .accessibilityHidden(look.spoken.isEmpty)
    }
}

/// The host's room: what is on offer (`flex: 1`), or its page's height with none. The face is over all of it, and the
/// page or its scroll view too. `overflow` hears when the page does not fit; nil once it scrolls.
struct NRichEditorHostFrame: Layout {
    let look: NRichEditorHostLook
    let overflow: NOptionListOverflow?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let height = proposal.height.flatMap { $0.isFinite ? $0 : nil }
        if let width, let height {
            return CGSize(width: width, height: height)
        }
        let page = subviews.last?.sizeThatFits(ProposedViewSize(width: width, height: nil)) ?? .zero
        return CGSize(width: width ?? page.width, height: height ?? page.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        if let overflow, let page = subviews.last {
            let height = page.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)).height
            if height > bounds.height + 0.5 {
                overflow.report()
            }
        }
        for subview in subviews {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        }
    }
}

/// What a part of the page is.
enum NRichEditorHostPart: LayoutValueKey {
    /// A SwiftUI document, with its own padding.
    case document
    /// The status and the notice.
    case words
    /// The view an AppKit editor is built in.
    case element
    /// The view that hears clicks and keys, over the whole page.
    case probe

    static let defaultValue = NRichEditorHostPart.document
}

/// The page, top to bottom: the status and the notice, then the document. As tall as they are, or as the room on offer
/// when that is more, so the whole of it is the page.
struct NRichEditorHostPage: Layout {
    let look: NRichEditorHostLook

    private func flow(width: CGFloat) -> NRichEditorHostLook.Flow {
        MainActor.assumeIsolated { look.flow(width: width) }
    }

    private func width(_ proposal: ProposedViewSize, _ subviews: Subviews) -> CGFloat {
        if let width = proposal.width, width.isFinite {
            return width
        }
        let documents = subviews.filter { $0[NRichEditorHostPart.self] == .document }
        let widest = documents.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        return max(widest, MainActor.assumeIsolated { look.naturalWidth })
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = width(proposal, subviews)
        let padding = NMarkdownPage.padding
        var height = flow(width: width).height
        var isEmpty = true
        for subview in subviews {
            switch subview[NRichEditorHostPart.self] {
            case .document:
                height += subview.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
                isEmpty = false
            case .element:
                let column = NRichEditorHostLook.column(width: width)
                let element = subview.sizeThatFits(ProposedViewSize(width: column.width, height: nil))
                height += element.height + padding.top + padding.bottom
                isEmpty = false
            case .words, .probe:
                continue
            }
        }
        if isEmpty {
            // Nothing mounted yet: `.md-body` is there, with its padding.
            height += padding.top + padding.bottom
        }
        let offered = proposal.height.flatMap { $0.isFinite ? $0 : nil } ?? 0
        return CGSize(width: width, height: max(height, offered))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        look.state.origin = bounds.origin
        look.state.width = bounds.width
        let start = flow(width: bounds.width).height
        var top = bounds.minY + start
        for subview in subviews {
            switch subview[NRichEditorHostPart.self] {
            case .document:
                let offer = ProposedViewSize(width: bounds.width, height: nil)
                subview.place(at: CGPoint(x: bounds.minX, y: top), anchor: .topLeading, proposal: offer)
                top += subview.sizeThatFits(offer).height
            case .element:
                let column = NRichEditorHostLook.column(width: bounds.width)
                subview.place(
                    at: CGPoint(x: bounds.minX + column.left, y: top + NMarkdownPage.padding.top),
                    anchor: .topLeading, proposal: ProposedViewSize(width: column.width, height: nil))
            case .words:
                subview.place(
                    at: bounds.origin, anchor: .topLeading,
                    proposal: ProposedViewSize(width: bounds.width, height: start))
            case .probe:
                subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
            }
        }
    }
}
