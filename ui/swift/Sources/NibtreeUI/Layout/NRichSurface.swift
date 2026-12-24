import AppKit
import NibtreeTokens
import SwiftUI

/// The view over a rich document's page that takes the pointer and the keyboard and shows the caret. The page's canvas
/// draws the words and the selection.
struct NRichSurfaceMount: NSViewRepresentable {
    let model: NRichEditorModel
    let label: String
    let palette: Palette

    func makeNSView(context: Context) -> NRichSurface {
        let view = NRichSurface(model: model)
        update(view)
        return view
    }

    func updateNSView(_ view: NRichSurface, context: Context) {
        update(view)
    }

    private func update(_ view: NRichSurface) {
        model.surface = view
        view.setAccessibilityLabel(label)
        view.paint(caret: palette.cgColor(.text), accent: palette.cgColor(.accent))
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NRichSurface, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }
}

final class NRichSurface: NSView {
    let model: NRichEditorModel
    private let indicator = NSTextInsertionIndicator(frame: .zero)
    private var accent: CGColor?
    /// What a drag goes on selecting: words after a double click, blocks after a triple one.
    private var clicks = 1
    private var pressed: NRichSelection?
    /// Where Up and Down aim, while they are the only keys.
    var goal: CGFloat?

    init(model: NRichEditorModel) {
        self.model = model
        super.init(frame: .zero)
        focusRingType = .none
        indicator.displayMode = .hidden
        addSubview(indicator)
        setAccessibilityElement(true)
        setAccessibilityRole(.textArea)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { model.isEditable }

    /// The caret's own view takes no clicks.
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }

    var hasKeyboard: Bool { window?.firstResponder === self }

    // MARK: Drawing

    func paint(caret: CGColor, accent: CGColor) {
        indicator.color = NSColor(cgColor: caret)
        self.accent = accent
        caretMoved(scrolls: false)
    }

    /// Puts the caret where the model has it, and into view once the page is laid out.
    func caretMoved(scrolls: Bool = true) {
        let draft = model.draft
        let isShown = hasKeyboard && window?.isKeyWindow ?? false && draft.selection.isEmpty && !draft.current.isAtom
        if isShown, let caret = model.geometry?.caret(draft.caret) {
            indicator.frame = CGRect(x: caret.minX - 0.5, y: caret.minY, width: 2, height: caret.height)
            indicator.displayMode = .automatic
        } else {
            indicator.displayMode = .hidden
        }
        needsDisplay = true
        if scrolls, hasKeyboard {
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated { self?.showCaret() }
            }
        }
    }

    private func showCaret() {
        if let caret = model.geometry?.caret(model.draft.caret) {
            scrollToVisible(caret.insetBy(dx: 0, dy: -NMarkdownEditorLook.blockGap / 2))
        }
    }

    /// The outline of a chosen rule or piece of HTML, and the line under words being composed.
    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext, let accent, let geometry = model.geometry,
            hasKeyboard
        else {
            return
        }
        let (draft, outline) = (model.draft, NMarkdownEditorLook.outline)
        context.setStrokeColor(accent)
        context.setLineWidth(outline)
        for block in draft.touched where draft.document.blocks[block].isAtom {
            if let rect = geometry.atom(block) {
                context.stroke(rect.insetBy(dx: -outline / 2, dy: -outline / 2))
            }
        }
        if let marked = model.marked, marked.low.block == marked.high.block {
            context.setFillColor(accent)
            for box in geometry.boxes(marked.low.block, marked.low.offset..<marked.high.offset) {
                context.fill(CGRect(x: box.minX, y: box.maxY - outline, width: box.width, height: 1))
            }
        }
    }

    // MARK: Being on screen

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        // The page gets a scroll view once it is too long, and with it a new surface, which goes on where this one was.
        if newWindow == nil, hasKeyboard {
            model.wantsKeyboard = true
        }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        guard let window else {
            return
        }
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            NotificationCenter.default.addObserver(
                self, selector: #selector(windowChanged), name: name, object: window)
        }
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.settle() }
        }
    }

    private func settle() {
        if model.wantsKeyboard, model.isEditable, let window, model.surface === self {
            model.wantsKeyboard = false
            window.makeFirstResponder(self)
        }
        model.loadNear()
    }

    override func setFrameSize(_ newSize: NSSize) {
        let isNew = newSize != frame.size
        super.setFrameSize(newSize)
        if isNew {
            // The rows may have changed with the width.
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    self?.caretMoved(scrolls: false)
                    self?.model.loadNear()
                }
            }
        }
    }

    @objc private func windowChanged() {
        caretMoved(scrolls: false)
    }

    override func becomeFirstResponder() -> Bool {
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.caretMoved(scrolls: false) }
        }
        return super.becomeFirstResponder()
    }

    override func resignFirstResponder() -> Bool {
        endComposing()
        model.flush()
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.caretMoved(scrolls: false) }
        }
        return super.resignFirstResponder()
    }

    // MARK: The pointer

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(
            NSTrackingArea(
                rect: .zero, options: [.mouseMoved, .cursorUpdate, .activeInKeyWindow, .inVisibleRect], owner: self,
                userInfo: nil))
    }

    override func cursorUpdate(with event: NSEvent) { point(event) }

    override func mouseMoved(with event: NSEvent) { point(event) }

    private func point(_ event: NSEvent) {
        let spot = convert(event.locationInWindow, from: nil)
        let sheet = model.geometry?.sheet
        let isButton = sheet?.press(at: spot) != nil || sheet?.link(at: spot) != nil
        (isButton ? NSCursor.pointingHand : model.isEditable ? .iBeam : .arrow).set()
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard let geometry = model.geometry else {
            return
        }
        if event.modifierFlags.contains(.command) || event.modifierFlags.contains(.control),
            let link = geometry.sheet.link(at: point) {
            model.follow(link)
            return
        }
        guard model.isEditable else {
            super.mouseDown(with: event)
            return
        }
        window?.makeFirstResponder(self)
        endComposing()
        if case .task(let item)? = geometry.sheet.press(at: point) {
            model.edit { $0.toggleTask(item) }
            return
        }
        guard let spot = geometry.spot(at: point).map({ model.draft.settled($0) }) else {
            return
        }
        goal = nil
        clicks = event.clickCount
        let start = selection(at: spot)
        if event.modifierFlags.contains(.shift) {
            pressed = NRichSelection(model.draft.selection.anchor)
            select(to: spot)
        } else {
            pressed = start
            model.select(start)
        }
    }

    private func selection(at spot: NRichSpot) -> NRichSelection {
        switch clicks {
        case ...1: NRichSelection(spot)
        case 2: model.draft.word(at: spot)
        default: model.draft.whole(spot.block)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if pressed != nil, let spot = model.geometry?.spot(at: point) {
            autoscroll(with: event)
            select(to: model.draft.settled(spot))
        }
    }

    override func mouseUp(with event: NSEvent) {
        pressed = nil
    }

    /// Selects from what was pressed to `spot`.
    private func select(to spot: NRichSpot) {
        guard let pressed else {
            return
        }
        let other = selection(at: spot)
        let next = other.low < pressed.low
            ? NRichSelection(anchor: pressed.high, head: other.low)
            : NRichSelection(anchor: pressed.low, head: max(pressed.high, other.high))
        if next != model.draft.selection {
            model.select(next)
        }
    }

    override func scrollWheel(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let isSideways = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)
        if !isSideways || !model.shift(at: point, by: -event.scrollingDeltaX) {
            super.scrollWheel(with: event)
        }
    }
}
