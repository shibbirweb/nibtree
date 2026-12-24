import NibtreeTokens
import SwiftUI

/// An image canvas's sizes and drawing, from ImageCanvas.svelte's rules: the checkerboard fills the box, and the image
/// stands in the middle of the room inside the padding, or starts at the padding when it is larger.
struct NImageCanvasLook: Sendable {
    /// ImageCanvas.svelte's `box-shadow: 0 0 0 1px`.
    static let ring: CGFloat = 1
    static let padding = GMMediaViewTokens.padding

    let image: NCanvasImage
    /// The size the image is drawn at; zero without one.
    let drawn: CGSize

    init(image: NCanvasImage, scale: Double?) {
        self.image = image
        drawn = image.natural.map { Self.drawn($0, scale: scale) } ?? .zero
    }

    /// The width is whole points, at least one, and the height follows it, as with CSS `height: auto`.
    static func drawn(_ natural: CGSize, scale: Double?) -> CGSize {
        guard let scale, natural.width > 0 else {
            return natural
        }
        let width = max(1, (natural.width * scale).rounded())
        return CGSize(width: width, height: width * natural.height / natural.width)
    }

    /// The image and the padding around it: what scrolls.
    var content: CGSize {
        CGSize(width: drawn.width + 2 * Self.padding, height: drawn.height + 2 * Self.padding)
    }

    /// The canvas fills the room it is offered; without one it is as big as its content.
    func boxSize(_ proposal: ProposedViewSize) -> CGSize {
        CGSize(
            width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? content.width,
            height: proposal.height.flatMap { $0.isFinite ? $0 : nil } ?? content.height)
    }

    func overflows(_ box: CGSize) -> Bool {
        content.width > box.width + 0.5 || content.height > box.height + 0.5
    }

    /// Where the image stands in a box, or in the page that scrolls, on whole device pixels as WebKit paints it.
    func imageRect(in box: CGSize, scale: CGFloat) -> CGRect {
        let (left, width) = Self.span(drawn.width, in: box.width, scale: scale)
        let (top, height) = Self.span(drawn.height, in: box.height, scale: scale)
        return CGRect(x: left, y: top, width: width, height: height)
    }

    private static func span(_ length: CGFloat, in room: CGFloat, scale: CGFloat) -> (CGFloat, CGFloat) {
        let start = padding + max(0, (room - 2 * padding - length) / 2)
        let first = (start * scale).rounded() / scale
        let last = ((start + length) * scale).rounded() / scale
        return (first, last - first)
    }

    /// The colored squares of the checkerboard: the top right and the bottom left quarter of each tile.
    static func squares(in box: CGSize) -> [CGRect] {
        let tile = GMMediaViewTokens.checker
        let half = tile / 2
        var squares: [CGRect] = []
        for top in stride(from: 0, to: box.height, by: tile) {
            for left in stride(from: 0, to: box.width, by: tile) {
                squares.append(CGRect(x: left + half, y: top, width: half, height: half))
                squares.append(CGRect(x: left, y: top + half, width: half, height: half))
            }
        }
        return squares
    }

    func drawBoard(size: CGSize, palette: Palette, in cg: CGContext) {
        cg.setFillColor(palette.cgColor(.editorBg))
        cg.fill(CGRect(origin: .zero, size: size))
        cg.setFillColor(palette.cgColor(.hover))
        cg.fill(Self.squares(in: size))
    }

    func drawImage(size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        guard image.natural != nil else {
            return
        }
        let rect = imageRect(in: size, scale: scale)
        // Only around the image: a transparent one shows the checkerboard, not the ring's color.
        cg.addRect(rect.insetBy(dx: -Self.ring, dy: -Self.ring))
        cg.addRect(rect)
        cg.setFillColor(palette.cgColor(.border))
        cg.fillPath(using: .evenOdd)
        image.draw(in: rect, context: cg)
    }
}

/// The canvas's box: the checkerboard, and over it the scroll view once there is one. `overflow` hears when the image
/// does not fit; nil once it scrolls.
struct NImageCanvasFrame: Layout {
    let look: NImageCanvasLook
    let core: NImageCanvasCore
    let overflow: NOptionListOverflow?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        look.boxSize(proposal)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        if let overflow, look.overflows(bounds.size) {
            overflow.report()
        }
        core.placed(look.image, box: bounds.size)
        for subview in subviews {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        }
    }
}

/// The checkerboard, which never scrolls, and the image while no scroll view shows it, in one canvas.
struct NImageCanvasFace: View {
    let look: NImageCanvasLook
    let showsImage: Bool

    var body: some View {
        let (look, showsImage) = (look, showsImage)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    cg.clip(to: CGRect(origin: .zero, size: size))
                    look.drawBoard(size: size, palette: palette, in: cg)
                    if showsImage {
                        look.drawImage(size: size, palette: palette, scale: scale, in: cg)
                    }
                }
            }
        }
    }
}
