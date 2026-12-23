import AppKit
import NibtreeTokens
import SwiftUI

/// Which part of a code view a subview is.
enum NCodeViewPart: LayoutValueKey {
    enum Part {
        case face, pages, copy
    }

    static let defaultValue = Part.face
}

/// The code view's room: the face over all of it, the pages inside the border and the Copy button in the corner.
/// `overflow` hears when the code does not fit; nil once it scrolls.
struct NCodeViewFrame: Layout {
    let look: NCodeViewLook
    let overflow: NOptionListOverflow?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        look.boxSize(width: proposal.width.flatMap { $0.isFinite ? $0 : nil })
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let border = NCodeViewLook.cssBorder
        let inside = CGSize(
            width: max(0, bounds.width - 2 * border), height: max(0, bounds.height - 2 * border))
        look.state.origin = bounds.origin
        if let overflow, look.overflows(bounds.size) {
            overflow.report()
        }
        for subview in subviews {
            switch subview[NCodeViewPart.self] {
            case .face:
                subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
            case .pages:
                subview.place(
                    at: CGPoint(x: bounds.minX + border, y: bounds.minY + border), anchor: .topLeading,
                    proposal: ProposedViewSize(inside))
            case .copy:
                subview.place(
                    at: CGPoint(x: bounds.maxX - border - GMSpace.s3, y: bounds.minY + border + GMSpace.s3),
                    anchor: .topTrailing, proposal: .unspecified)
            }
        }
    }
}

/// The box, and the numbers and code while no pages show them, in one canvas.
struct NCodeViewFace: View {
    let look: NCodeViewLook
    let words: Bool

    var body: some View {
        let (look, words) = (look, words)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    look.drawBox(size: size, palette: palette, scale: scale, in: cg)
                    if words {
                        look.drawWords(size: size, palette: palette, scale: scale, in: cg)
                    }
                }
            }
        }
    }
}

/// The code in chunks, only the ones in sight: drawn, or selectable once `live`. In a scroll view once `scrolls`,
/// where the line numbers stay at the left.
struct NCodeViewPages: View {
    let look: NCodeViewLook
    let live: Bool
    let scrolls: Bool

    var body: some View {
        Group {
            if scrolls {
                GeometryReader { room in
                    ScrollView(look.axes) {
                        // Never smaller than the box, so short code stays in the top left corner.
                        chunks.frame(
                            minWidth: room.size.width, minHeight: room.size.height, alignment: .topLeading)
                    }
                    .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
                    .defaultScrollAnchor(.topLeading)
                }
            } else {
                chunks
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: NCodeViewLook.innerRadius, style: .circular))
    }

    private var chunks: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(look.chunks, id: \.lowerBound) { rows in
                NCodeViewChunk(look: look, rows: rows, live: live, scrolls: scrolls)
            }
        }
    }
}

private struct NCodeViewChunk: View {
    let look: NCodeViewLook
    let rows: Range<Int>
    let live: Bool
    let scrolls: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            if live {
                NCodeViewText(look: look, rows: rows)
                    .offset(x: look.gutter + NCodeViewLook.codeLeft, y: look.top(rows))
            } else {
                NCodeViewCanvas(look: look, rows: rows, numbers: false)
            }
            if look.numbered, scrolls {
                numbers.visualEffect { content, proxy in
                    content.offset(x: max(0, -proxy.frame(in: .scrollView).minX))
                }
            } else if look.numbered {
                numbers
            }
        }
        .frame(width: look.pageSize.width, height: look.height(rows), alignment: .topLeading)
    }

    private var numbers: some View {
        NCodeViewCanvas(look: look, rows: rows, numbers: true).frame(width: look.gutter)
    }
}

/// A chunk's code, or its line numbers on their own background, which hides the code scrolled under them.
private struct NCodeViewCanvas: View {
    let look: NCodeViewLook
    let rows: Range<Int>
    let numbers: Bool

    var body: some View {
        let (look, rows, numbers) = (look, rows, numbers)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                let top = look.top(rows)
                context.withCGContext { cg in
                    if numbers {
                        cg.setFillColor(palette.cgColor(.editorGutter))
                        cg.fill(CGRect(origin: .zero, size: size))
                        look.drawNumbers(rows, left: 0, top: top, palette: palette, scale: scale, in: cg)
                    } else {
                        look.drawCode(
                            rows, left: look.gutter + NCodeViewLook.codeLeft, top: top, palette: palette,
                            scale: scale, in: cg)
                    }
                }
            }
        }
    }
}

/// A chunk's code as SwiftUI's own text, moved onto WebKit's line boxes like a selectable `NText`.
private struct NCodeViewText: View {
    let look: NCodeViewLook
    let rows: Range<Int>
    @Environment(\.nibtreePalette) private var palette

    var body: some View {
        let line = look.line
        Text(look.page.text(rows, palette: palette))
            .font(NTypography.font(look.numberFont))
            .lineSpacing(max(0, line.between))
            .fixedSize()
            .padding(EdgeInsets(top: line.top, leading: 0, bottom: line.bottom, trailing: 0))
            .textSelection(.enabled)
    }
}

/// The Copy button, which says "Copied" for a moment.
struct NCodeViewCopy: View {
    let source: String
    @State private var copied = false
    @State private var hovering = false

    private static let labelFont = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.xsmall)
    private static let borderWidth: CGFloat = 1

    var body: some View {
        let hovering = hovering
        let words = NTextEngine.layout(
            copied ? "Copied" : "Copy", font: Self.labelFont, kerning: 0, tabular: false, truncate: false, width: nil)
        let width = words.width + 2 * (GMSpace.s4 + Self.borderWidth)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    Self.draw(
                        words, width: width, hovering: hovering, size: size, palette: palette, scale: scale, in: cg)
                }
            }
        }
        // Whole points, so the button's right edge is exactly where the web's is.
        .frame(width: width.rounded(.up), height: GMCodeViewTokens.copyHeight)
        .contentShape(Rectangle())
        .onHover { self.hovering = $0 }
        .onTapGesture(perform: copy)
        .accessibilityRepresentation {
            Button(copied ? "Copied" : "Copy", action: copy)
        }
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(source, forType: .string)
        copied = true
        Task {
            try? await Task.sleep(for: .milliseconds(1200))
            copied = false
        }
    }

    @MainActor
    private static func draw(
        _ words: NTextEngine.Layout, width: CGFloat, hovering: Bool, size: CGSize, palette: Palette, scale: CGFloat,
        in cg: CGContext
    ) {
        let left = size.width - width
        let edge = (left * scale).rounded() / scale
        let box = CGRect(x: edge, y: 0, width: size.width - edge, height: size.height)
        let radius = GMRadius.small
        let outer = CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil)
        cg.addPath(outer)
        cg.setFillColor(palette.cgColor(.panel))
        cg.fillPath()
        cg.addPath(outer)
        cg.addPath(
            CGPath(
                roundedRect: box.insetBy(dx: borderWidth, dy: borderWidth), cornerWidth: radius - borderWidth,
                cornerHeight: radius - borderWidth, transform: nil))
        cg.setFillColor(palette.cgColor(.borderStrong))
        cg.fillPath(using: .evenOdd)
        let line = NTextMetrics.lineBox(labelFont, lineHeight: nil)
        cg.saveGState()
        cg.translateBy(x: left + borderWidth + GMSpace.s4, y: (size.height - line.height) / 2)
        NTextEngine.draw(
            words, line: line, color: palette.cgColor(hovering ? .text : .textDim), strike: nil, scale: scale, in: cg)
        cg.restoreGState()
    }
}
