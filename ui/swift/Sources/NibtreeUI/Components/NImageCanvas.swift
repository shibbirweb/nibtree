import SwiftUI

/// An image on a checkerboard (so transparency shows), centered and scrollable, drawn at `scale` times its real size:
/// the Swift side of ui/web `ImageCanvas` (docs/components/ImageCanvas.md). It fills the room it is given. A media
/// view and a compare are built on it: `onMeasure` tells the image's real size (nil when it could not be read) and the box's,
/// so the caller can work out the fitting zoom with `NZoom.fit`, and `onZoom` asks for a step in (true) or out on Cmd
/// or Ctrl + wheel, or a pinch.
///
/// `src` is a `data:` or a `file:` URL, read at once; anything else counts as an image that could not load. Without a
/// `scale` the image has its real size. The first frame of an animated image is shown.
///
/// Where the web hands out its scrolling element (`element`), keep an `NImageCanvasControl` and pass it to
/// `control(_:)`.
public struct NImageCanvas: View {
    private let alt: String
    private let look: NImageCanvasLook
    private let onMeasure: ((CGSize?, CGSize) -> Void)?
    private let onZoom: ((Bool) -> Void)?
    private let onScroll: (() -> Void)?
    private let onError: (() -> Void)?
    private var controller: NImageCanvasControl?
    @State private var core = NImageCanvasCore()
    /// A scroll view shows the image: it did not fit once, or the pointer came to a canvas that zooms.
    @State private var hosted = false

    public init(
        src: String, alt: String, scale: Double? = nil, onMeasure: ((CGSize?, CGSize) -> Void)? = nil,
        onZoom: ((Bool) -> Void)? = nil, onScroll: (() -> Void)? = nil, onError: (() -> Void)? = nil
    ) {
        self.alt = alt
        look = NImageCanvasLook(image: NCanvasImage.load(src), scale: scale)
        self.onMeasure = onMeasure
        self.onZoom = onZoom
        self.onScroll = onScroll
        self.onError = onError
    }

    /// The canvas with its scrolling in `control`.
    public func control(_ control: NImageCanvasControl) -> Self {
        var canvas = self
        canvas.controller = control
        return canvas
    }

    public var body: some View {
        let core = wired()
        let zooms = onZoom != nil
        NImageCanvasFrame(
            look: look, core: core, overflow: hosted ? nil : NOptionListOverflow(scrolls: $hosted)
        ) {
            NImageCanvasFace(look: look, showsImage: !hosted)
            if hosted {
                NImageCanvasHost(core: core, look: look)
            }
        }
        .onHover { inside in
            if inside, zooms {
                hosted = true
            }
        }
        .layoutValue(key: NStackGrows.self, value: true)
        .layoutValue(key: NStackShrinks.self, value: true)
        .accessibilityRepresentation {
            if !alt.isEmpty {
                Text(alt).accessibilityAddTraits(.isImage)
            }
        }
    }

    /// The canvas's core with this body's handlers.
    private func wired() -> NImageCanvasCore {
        core.onMeasure = onMeasure
        core.onZoom = onZoom
        core.onScroll = onScroll
        core.onError = onError
        controller?.core = core
        return core
    }
}

/// Scrolls an `NImageCanvas` from outside, such as the other side of a compare: keep one next to the canvas's state and
/// hand it to `NImageCanvas.control(_:)`. An image that always fitted has nothing to scroll.
@MainActor
public final class NImageCanvasControl {
    weak var core: NImageCanvasCore?

    public init() {}

    /// The part of the page (the image and its padding) in view; nil while the image does not scroll.
    public var seen: CGRect? { core?.host?.contentView.bounds }

    /// The page's size; nil while the image does not scroll.
    public var page: CGSize? { core?.host?.documentView?.frame.size }

    /// Scrolls so the view starts at `corner` of the page, or as near as it goes.
    public func scroll(to corner: CGPoint) {
        core?.host?.scroll(to: corner)
    }
}
