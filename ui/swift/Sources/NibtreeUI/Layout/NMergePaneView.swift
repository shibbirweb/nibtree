import AppKit
import NibtreeCode
import Observation
import SwiftUI

/// The props of a merge's last body that one of its live panes needs.
struct NMergePaneProps {
    let pane: NMergePane
    let value: String
    let language: NCodeLanguage
    let chunks: [NMergeChunk]
    /// The buttons of each chunk, from left to right.
    let actions: [NMergePaneLook.Action]
    let label: String
    let extensions: [NCodeEditorExtension]
    /// Hears what is typed; nil for a side, which is read only.
    let onedit: (@MainActor (String) -> Void)?
    let onpress: @MainActor (NMergePaneLook.Action, Int) -> Void
}

/// A live pane: a macOS text view in a scroll view, beside its numbers and its chunks' buttons.
struct NMergePaneMount: NSViewRepresentable {
    let props: NMergePaneProps
    let scroll: NMergeScroll
    let takesKeyboard: Bool

    func makeNSView(context: Context) -> NMergePaneView {
        let view = NMergePaneView(props: props, palette: context.environment.nibtreePalette, partner: scroll)
        view.wantsKeyboard = takesKeyboard
        return view
    }

    func updateNSView(_ view: NMergePaneView, context: Context) {
        view.show(props, palette: context.environment.nibtreePalette)
    }

    /// The frame gives every pane its room.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NMergePaneView, context: Context) -> CGSize? {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let height = proposal.height.flatMap { $0.isFinite ? $0 : nil }
        return CGSize(width: width ?? 0, height: height ?? 0)
    }

    static func dismantleNSView(_ view: NMergePaneView, coordinator: ()) {
        view.close()
    }
}

/// Keeps the three panes at the same height, and tells the ribbons where the panes are.
@MainActor
@Observable
final class NMergeScroll {
    private struct Member {
        weak var view: NMergePaneView?
    }

    /// Nil until all three panes are live.
    private(set) var extents: NMergeExtents?
    @ObservationIgnored private var members: [NMergePane: Member] = [:]
    @ObservationIgnored private var isMoving = false
    @ObservationIgnored private var isWaiting = false

    func join(_ view: NMergePaneView) {
        members[view.pane] = Member(view: view)
        changed()
    }

    func leave(_ view: NMergePaneView) {
        if members[view.pane]?.view === view {
            members[view.pane] = nil
        }
    }

    /// A pane was scrolled: the others follow, as far as their text goes.
    func moved(_ view: NMergePaneView) {
        guard !isMoving else {
            return
        }
        isMoving = true
        for member in members.values {
            if let other = member.view, other !== view {
                other.follow(view.offset)
            }
        }
        isMoving = false
        changed()
    }

    /// Measures on a later turn of the main queue, as the web does in the next frame: a view update under way must not
    /// change what it reads.
    func changed() {
        guard !isWaiting else {
            return
        }
        isWaiting = true
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.measure() }
        }
    }

    private func measure() {
        isWaiting = false
        guard let left = members[.left]?.view, let result = members[.result]?.view,
            let right = members[.right]?.view
        else {
            return
        }
        let next = NMergeExtents(left: left.extent, result: result.extent, right: right.extent)
        if next != extents {
            extents = next
        }
    }
}

final class NMergePaneView: NSView {
    let pane: NMergePane
    let text = NCodeEditorText()
    var wantsKeyboard = false

    private let scroll = NSScrollView()
    private let gutter: NMergeGutterView
    private let partner: NMergeScroll
    private var props: NMergePaneProps
    private var palette: Palette
    private var look: NMergePaneLook
    private var cleanups: [@MainActor () -> Void]?

    init(props: NMergePaneProps, palette: Palette, partner: NMergeScroll) {
        pane = props.pane
        self.props = props
        self.palette = palette
        self.partner = partner
        look = NMergePaneLook(pane: props.pane, chunks: props.chunks, actions: props.actions, lines: 1)
        gutter = NMergeGutterView(text: text, scroll: scroll, look: look, palette: palette)
        super.init(frame: .zero)
        scroll.borderType = .noBorder
        scroll.drawsBackground = true
        scroll.autohidesScrollers = true
        scroll.hasHorizontalScroller = true
        // The left pane's bar would stand between its text and its numbers; the other two scroll it.
        scroll.hasVerticalScroller = pane != .left
        scroll.automaticallyAdjustsContentInsets = false
        // A bounce in one pane alone would pull the panes apart.
        scroll.verticalScrollElasticity = .none
        scroll.documentView = text
        scroll.contentView.postsBoundsChangedNotifications = true
        addSubview(scroll)
        addSubview(gutter)
        NotificationCenter.default.addObserver(
            self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        text.marksActiveLine = false
        text.isEditable = pane == .result
        text.onresize = { [weak self] in self?.refresh() }
        text.onbackground = { [weak self] rect, cg in self?.drawTints(rect, in: cg) }
        gutter.onpress = { [weak self] action, index in self?.props.onpress(action, index) }
        paint()
        text.language = props.language
        text.load(props.value)
        show(props, palette: palette)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var isFlipped: Bool { true }

    // MARK: Props

    /// Runs for every step of a scroll too, as the ribbons move, so it only redraws what changed.
    func show(_ next: NMergePaneProps, palette: Palette) {
        let last = props
        props = next
        text.onedit = next.onedit
        text.language = next.language
        text.setAccessibilityLabel(next.label)
        // Text set from outside, such as an applied chunk. What was typed here comes back as it is.
        if next.value != last.value {
            text.replace(with: next.value)
        }
        let isRepainted = palette != self.palette
        if isRepainted {
            self.palette = palette
            paint()
        }
        if isRepainted || next.chunks != last.chunks || next.actions != last.actions {
            refresh()
        }
    }

    private func paint() {
        text.paint(palette)
        scroll.backgroundColor = text.backgroundColor
    }

    /// The chunks, the colors or the text's lines are others now.
    private func refresh() {
        look = NMergePaneLook(pane: pane, chunks: props.chunks, actions: props.actions, lines: text.lineCount)
        gutter.show(look, palette: palette)
        text.needsDisplay = true
        needsLayout = true
        partner.changed()
    }

    private func drawTints(_ rect: CGRect, in cg: CGContext) {
        cg.saveGState()
        cg.clip(to: rect)
        look.drawTints(
            look.rows(from: rect.minY, to: rect.maxY), from: 0, to: text.bounds.width, top: 0, palette: palette,
            scale: max(1, window?.backingScaleFactor ?? 2), in: cg)
        cg.restoreGState()
    }

    // MARK: Layout

    override func layout() {
        super.layout()
        let column = min(look.gutter, bounds.width)
        let room = CGRect(
            x: look.isGutterLast ? 0 : column, y: 0, width: bounds.width - column, height: bounds.height)
        gutter.frame = CGRect(
            x: look.isGutterLast ? room.maxX : 0, y: 0, width: column, height: bounds.height)
        if scroll.frame != room {
            scroll.frame = room
        }
        text.fill(scroll.contentSize)
        gutter.follow()
    }

    // MARK: Scrolling

    var offset: CGFloat { scroll.contentView.bounds.minY }

    var extent: NMergeExtent { NMergeExtent(scroll: offset, lines: text.lineCount) }

    /// Goes to a height, or to the text's end when it is shorter.
    func follow(_ height: CGFloat) {
        let clip = scroll.contentView
        let goal = min(max(0, height), max(0, text.frame.height - clip.bounds.height))
        guard clip.bounds.minY != goal else {
            return
        }
        clip.scroll(to: CGPoint(x: clip.bounds.minX, y: goal))
        scroll.reflectScrolledClipView(clip)
    }

    @objc private func scrolled() {
        gutter.follow()
        partner.moved(self)
    }

    // MARK: Being on screen

    /// The app's extensions and the keyboard wait for a later turn of the main queue: they may change state, which a
    /// view update under way must not do.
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
        guard let window else {
            return
        }
        if cleanups == nil {
            cleanups = props.extensions.compactMap { $0.onready(text) }
        }
        if wantsKeyboard {
            wantsKeyboard = false
            window.makeFirstResponder(text)
        }
    }

    /// The pane is gone: the extensions' cleanups run on a later turn.
    func close() {
        text.onedit = nil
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
