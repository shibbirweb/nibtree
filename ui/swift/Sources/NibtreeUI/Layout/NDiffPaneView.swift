import AppKit
import SwiftUI

/// A live diff pane: a macOS text view in a scroll view, beside its numbers.
struct NDiffPaneMount: NSViewRepresentable {
    let look: NDiffPaneLook
    let scroll: NDiffScroll
    let label: String
    let extensions: [NCodeEditorExtension]

    func makeNSView(context: Context) -> NDiffPaneView {
        let view = NDiffPaneView(
            look: look, palette: context.environment.nibtreePalette, partner: scroll, extensions: extensions)
        view.name(label)
        return view
    }

    func updateNSView(_ view: NDiffPaneView, context: Context) {
        view.show(look, palette: context.environment.nibtreePalette)
        view.name(label)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NDiffPaneView, context: Context) -> CGSize? {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let height = proposal.height.flatMap { $0.isFinite ? $0 : nil }
        return CGSize(width: width ?? look.contentSize.width, height: height ?? look.contentSize.height)
    }

    static func dismantleNSView(_ view: NDiffPaneView, coordinator: ()) {
        view.close()
    }
}

/// Keeps the two sides of a diff at the same height, as they scroll as one on the web. Sideways each side scrolls
/// itself.
@MainActor
final class NDiffScroll {
    private struct Member {
        weak var pane: NDiffPaneView?
    }

    private var members: [Member] = []
    private var isMoving = false

    func join(_ pane: NDiffPaneView) {
        members.removeAll { $0.pane == nil || $0.pane === pane }
        // One that comes later starts where the other one is.
        if let first = members.first?.pane {
            pane.follow(first.offset)
        }
        members.append(Member(pane: pane))
    }

    func leave(_ pane: NDiffPaneView) {
        members.removeAll { $0.pane == nil || $0.pane === pane }
    }

    func moved(_ pane: NDiffPaneView) {
        guard !isMoving else {
            return
        }
        isMoving = true
        for member in members {
            if let other = member.pane, other !== pane {
                other.follow(pane.offset)
            }
        }
        isMoving = false
    }
}

final class NDiffPaneView: NSView {
    let text: NDiffPaneText
    private let scroll = NSScrollView()
    private let gutter: NDiffGutterView
    private let partner: NDiffScroll
    private let extensions: [NCodeEditorExtension]
    private var cleanups: [@MainActor () -> Void]?

    init(look: NDiffPaneLook, palette: Palette, partner: NDiffScroll, extensions: [NCodeEditorExtension]) {
        text = NDiffPaneText(look: look, palette: palette)
        gutter = NDiffGutterView(text: text, scroll: scroll)
        self.partner = partner
        self.extensions = extensions
        super.init(frame: .zero)
        scroll.borderType = .noBorder
        scroll.drawsBackground = true
        scroll.autohidesScrollers = true
        scroll.hasHorizontalScroller = true
        scroll.automaticallyAdjustsContentInsets = false
        // A bounce on one side alone would pull the sides apart.
        scroll.verticalScrollElasticity = .none
        scroll.documentView = text
        scroll.contentView.postsBoundsChangedNotifications = true
        addSubview(scroll)
        addSubview(gutter)
        NotificationCenter.default.addObserver(
            self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        dress()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var isFlipped: Bool { true }

    func show(_ look: NDiffPaneLook, palette: Palette) {
        let isSame = look.pane === text.look.pane
        text.show(look, palette: palette)
        dress()
        if !isSame {
            // Another text starts at its top.
            follow(0)
        }
    }

    /// The colors and the scroll bars that follow from the look.
    private func dress() {
        scroll.backgroundColor = text.backgroundColor
        // Both sides scroll as one, by the new side's bar.
        scroll.hasVerticalScroller = text.look.side == .modified
        gutter.needsDisplay = true
        needsLayout = true
    }

    func name(_ label: String) {
        text.setAccessibilityLabel(label)
    }

    // MARK: Layout

    override func layout() {
        super.layout()
        let look = text.look
        let column = min(look.gutter, bounds.width)
        let room = CGRect(
            x: look.isGutterLast ? 0 : column, y: 0, width: bounds.width - column, height: bounds.height)
        gutter.frame = CGRect(
            x: look.isGutterLast ? room.maxX : 0, y: 0, width: column, height: bounds.height)
        if scroll.frame != room {
            scroll.frame = room
        }
        fit()
        // A scroll bar that came or went left another room.
        fit()
        gutter.needsDisplay = true
    }

    /// Never smaller than the room it scrolls in, so a drag under the text still selects.
    private func fit() {
        let (look, room) = (text.look, scroll.contentSize)
        let size = CGSize(width: max(look.codeWidth, room.width), height: max(look.contentSize.height, room.height))
        if text.frame.size != size {
            text.setFrameSize(size)
        }
    }

    // MARK: Scrolling

    var offset: CGFloat { scroll.contentView.bounds.minY }

    func follow(_ height: CGFloat) {
        let clip = scroll.contentView
        guard clip.bounds.minY != height else {
            return
        }
        clip.scroll(to: CGPoint(x: clip.bounds.minX, y: height))
        scroll.reflectScrolledClipView(clip)
    }

    @objc private func scrolled() {
        gutter.needsDisplay = true
        partner.moved(self)
    }

    // MARK: Being on screen

    /// The app's extensions wait for a later turn of the main queue: they may change state, which a view update under
    /// way must not do.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else {
            return
        }
        partner.join(self)
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.settle() }
        }
    }

    private func settle() {
        if window != nil, cleanups == nil {
            cleanups = extensions.compactMap { $0.onready(text) }
        }
    }

    /// The pane is gone: the extensions' cleanups run on a later turn.
    func close() {
        partner.leave(self)
        guard let cleanups, !cleanups.isEmpty else {
            return
        }
        self.cleanups = []
        Task { @MainActor in
            cleanups.forEach { $0() }
        }
    }
}

/// The numbers and signs of a live pane, which stay while its text scrolls sideways.
final class NDiffGutterView: NSView {
    private let text: NDiffPaneText
    private let scroll: NSScrollView

    init(text: NDiffPaneText, scroll: NSScrollView) {
        self.text = text
        self.scroll = scroll
        super.init(frame: .zero)
        clipsToBounds = true
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var isFlipped: Bool { true }

    /// On the web the numbers are inside what scrolls.
    override func scrollWheel(with event: NSEvent) {
        scroll.scrollWheel(with: event)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else {
            return
        }
        let (look, palette) = (text.look, text.palette)
        let top = convert(CGPoint.zero, from: text).y
        cg.setFillColor(palette.cgColor(.editorBg))
        cg.fill(bounds)
        look.drawGutter(
            look.rows(from: -top, to: bounds.height - top), left: 0, top: top, bottom: bounds.height,
            palette: palette, scale: max(1, window?.backingScaleFactor ?? 2), in: cg)
    }
}
