import AppKit
import SwiftUI

/// What an image canvas keeps between its bodies: its handlers, its scroll view once there is one, and the sizes it
/// told last.
final class NImageCanvasCore: @unchecked Sendable {
    private struct Placed {
        let image: NCanvasImage
        let box: CGSize

        func isSame(as other: Placed?) -> Bool {
            image === other?.image && box == other?.box
        }
    }

    var onMeasure: ((CGSize?, CGSize) -> Void)?
    var onZoom: ((Bool) -> Void)?
    var onScroll: (() -> Void)?
    var onError: (() -> Void)?
    weak var host: NImageCanvasScroll?

    private var last: Placed?
    private var told: Placed?
    private var waiting = false

    /// The canvas was laid out. What changed is told on the next turn of the main queue, once: a handler changes the
    /// caller's state, which a layout under way must not do.
    func placed(_ image: NCanvasImage, box: CGSize) {
        guard onMeasure != nil || onError != nil else {
            return
        }
        let now = Placed(image: image, box: box)
        last = now
        guard !waiting, !now.isSame(as: told) else {
            return
        }
        waiting = true
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.tell() }
        }
    }

    @MainActor
    private func tell() {
        waiting = false
        guard let now = last, !now.isSame(as: told) else {
            return
        }
        let isNew = now.image !== told?.image
        told = now
        onMeasure?(now.image.natural, now.box)
        if isNew, now.image.natural == nil {
            onError?()
        }
    }
}

/// The image in an AppKit scroll view, there once the image does not fit or the pointer is over a canvas that zooms:
/// SwiftUI on macOS 14 cannot hear a wheel turn, nor scroll two views together.
struct NImageCanvasHost: NSViewRepresentable {
    let core: NImageCanvasCore
    let look: NImageCanvasLook

    func makeNSView(context: Context) -> NImageCanvasScroll {
        let view = NImageCanvasScroll(frame: .zero)
        update(view, palette: context.environment.nibtreePalette)
        return view
    }

    func updateNSView(_ view: NImageCanvasScroll, context: Context) {
        update(view, palette: context.environment.nibtreePalette)
    }

    private func update(_ view: NImageCanvasScroll, palette: Palette) {
        view.core = core
        core.host = view
        view.show(look, palette: palette)
    }
}

final class NImageCanvasScroll: NSScrollView {
    var core: NImageCanvasCore?
    private let page = NImageCanvasPage(frame: .zero)
    private var pinch = NPinchSteps()
    private var corner = CGPoint.zero
    private var waiting = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        drawsBackground = false
        automaticallyAdjustsContentInsets = false
        hasVerticalScroller = true
        hasHorizontalScroller = true
        autohidesScrollers = true
        documentView = page
        contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self, selector: #selector(clipMoved), name: NSView.boundsDidChangeNotification, object: contentView)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    func show(_ look: NImageCanvasLook, palette: Palette) {
        page.look = look
        page.palette = palette
        page.needsDisplay = true
        fitPage()
    }

    override func tile() {
        super.tile()
        fitPage()
    }

    /// The page is the image and its padding, and never smaller than the view, so a small image stays in the middle.
    private func fitPage() {
        guard let look = page.look else {
            return
        }
        let room = contentSize
        let size = CGSize(width: max(room.width, look.content.width), height: max(room.height, look.content.height))
        guard size != page.frame.size else {
            return
        }
        page.setFrameSize(size)
        page.needsDisplay = true
        // A smaller page: the place it was scrolled to may be past its end.
        scroll(to: contentView.bounds.origin)
    }

    private var fits: Bool {
        page.frame.width <= contentSize.width && page.frame.height <= contentSize.height
    }

    /// Scrolls to a corner of the page, or as near as it goes.
    func scroll(to corner: CGPoint) {
        var room = contentView.bounds
        room.origin = corner
        contentView.scroll(to: contentView.constrainBoundsRect(room).origin)
        reflectScrolledClipView(contentView)
    }

    /// Told once per turn of the main queue, like a web page's scroll event per frame.
    @objc private func clipMoved() {
        guard contentView.bounds.origin != corner else {
            return
        }
        corner = contentView.bounds.origin
        guard !waiting else {
            return
        }
        waiting = true
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.tellScroll() }
        }
    }

    private func tellScroll() {
        waiting = false
        core?.onScroll?()
    }

    override func scrollWheel(with event: NSEvent) {
        let asksZoom = !event.modifierFlags.isDisjoint(with: [.command, .control])
        if asksZoom, event.scrollingDeltaY != 0, let zoom = core?.onZoom {
            zoom(event.scrollingDeltaY > 0)
        } else if fits {
            // Nothing to scroll here: the view around it may.
            nextResponder?.scrollWheel(with: event)
        } else {
            super.scrollWheel(with: event)
        }
    }

    override func magnify(with event: NSEvent) {
        guard let zoom = core?.onZoom else {
            super.magnify(with: event)
            return
        }
        if event.phase == .began {
            pinch = NPinchSteps()
        }
        if let up = pinch.add(event.magnification) {
            zoom(up)
        }
    }
}

/// The image on its page. The checkerboard is behind the scroll view and does not move.
private final class NImageCanvasPage: NSView {
    var look: NImageCanvasLook?
    var palette = Palette.light

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let look, let cg = NSGraphicsContext.current?.cgContext else {
            return
        }
        look.drawImage(size: bounds.size, palette: palette, scale: window?.backingScaleFactor ?? 2, in: cg)
    }
}
