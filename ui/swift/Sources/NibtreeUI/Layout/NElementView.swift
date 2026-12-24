import AppKit
import SwiftUI

/// The AppKit view of an `NElementHost` with an `onready`.
struct NElementMount: NSViewRepresentable {
    let box: NElementHostBox
    let clip: Bool
    let onready: NElementView.Ready

    func makeNSView(context: Context) -> NElementView {
        let view = NElementView(onready: onready)
        update(view)
        return view
    }

    func updateNSView(_ view: NElementView, context: Context) {
        update(view)
    }

    private func update(_ view: NElementView) {
        view.stretches = box.stretch
        view.sizesHost = box.fill == .none && !box.stretch
        view.clipsToBounds = clip
        view.isHidden = box.hidden
    }

    /// The room on offer, or with none the room the mounted views take.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NElementView, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: nsView.extent)
    }

    static func dismantleNSView(_ view: NElementView, coordinator: ()) {
        view.close()
    }
}

/// The element the app mounts its views in. It counts from the top, like a web page.
class NElementView: NSView {
    /// Gets the element; the function it may return runs when the element goes.
    typealias Ready = @MainActor (NSView) -> (@MainActor () -> Void)?

    /// The mounted views share the height and take the whole width.
    var stretches = false {
        didSet {
            if stretches != oldValue {
                needsLayout = true
            }
        }
    }

    /// The host is as big as the mounted views, so it must hear when they change.
    var sizesHost = false

    // Final, as the subclass in another file must not refer to them: the debug build does not link otherwise.
    private final var onready: Ready?
    private final var cleanup: (@MainActor () -> Void)?
    private final var waiting = false
    private final var told = CGSize.zero

    init(onready: @escaping Ready) {
        self.onready = onready
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override var isFlipped: Bool { true }

    /// The right and the lowest edge of the mounted views.
    var extent: CGSize {
        subviews.reduce(into: CGSize.zero) { size, view in
            size.width = max(size.width, view.frame.maxX)
            size.height = max(size.height, view.frame.maxY)
        }
    }

    /// Told on a later turn of the main queue: the app's handler changes its state, which a view update under way
    /// must not do.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil, onready != nil, !waiting else {
            return
        }
        waiting = true
        Task { @MainActor [weak self] in
            self?.tell()
        }
    }

    private final func tell() {
        waiting = false
        guard window != nil, let onready else {
            return
        }
        self.onready = nil
        cleanup = onready(self)
    }

    /// The host is gone: an `onready` still waiting is dropped, and the cleanup runs on a later turn.
    func close() {
        onready = nil
        guard let cleanup else {
            return
        }
        self.cleanup = nil
        Task { @MainActor in
            cleanup()
        }
    }

    override func didAddSubview(_ subview: NSView) {
        super.didAddSubview(subview)
        subview.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(
            self, selector: #selector(mountedMoved), name: NSView.frameDidChangeNotification, object: subview)
        needsLayout = true
    }

    /// A mounted view changed its own frame, such as an editor whose text got another line.
    @objc private final func mountedMoved() {
        if sizesHost {
            needsLayout = true
        }
    }

    override func willRemoveSubview(_ subview: NSView) {
        super.willRemoveSubview(subview)
        NotificationCenter.default.removeObserver(
            self, name: NSView.frameDidChangeNotification, object: subview)
        needsLayout = true
    }

    override func resizeSubviews(withOldSize oldSize: NSSize) {
        super.resizeSubviews(withOldSize: oldSize)
        needsLayout = true
    }

    override func layout() {
        super.layout()
        if stretches {
            share()
        }
        guard sizesHost, extent != told else {
            return
        }
        told = extent
        invalidateIntrinsicContentSize()
    }

    private final func share() {
        let height = bounds.height / CGFloat(max(1, subviews.count))
        for (index, view) in subviews.enumerated() {
            let frame = CGRect(x: 0, y: height * CGFloat(index), width: bounds.width, height: height)
            if view.frame != frame {
                view.frame = frame
            }
        }
    }
}
