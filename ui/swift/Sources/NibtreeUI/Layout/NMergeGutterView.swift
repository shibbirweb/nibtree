import AppKit
import NibtreeTokens

/// The numbers of a live merge pane with its chunks' buttons, which stay while its text scrolls sideways.
final class NMergeGutterView: NSView {
    var onpress: (@MainActor (NMergePaneLook.Action, Int) -> Void)?

    private let text: NCodeEditorText
    private let scroll: NSScrollView
    /// As high as the text; it moves with it, and the buttons in it.
    private let strip = NMergeGutterStrip()
    private var look: NMergePaneLook
    private var palette: Palette
    private var buttons: [NMergeGutterButton] = []

    init(text: NCodeEditorText, scroll: NSScrollView, look: NMergePaneLook, palette: Palette) {
        self.text = text
        self.scroll = scroll
        self.look = look
        self.palette = palette
        super.init(frame: .zero)
        clipsToBounds = true
        setAccessibilityElement(false)
        addSubview(strip)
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

    func show(_ look: NMergePaneLook, palette: Palette) {
        self.look = look
        self.palette = palette
        while buttons.count > look.buttons.count {
            buttons.removeLast().removeFromSuperview()
        }
        while buttons.count < look.buttons.count {
            let button = NMergeGutterButton(palette: palette)
            strip.addSubview(button)
            buttons.append(button)
        }
        for (button, mark) in zip(buttons, look.buttons) {
            button.show(mark, title: look.title(mark), box: look.box(mark), palette: palette)
            button.onpress = { [weak self] in self?.onpress?(mark.action, mark.index) }
        }
        needsDisplay = true
    }

    /// The text's top, from this view's.
    private var top: CGFloat { convert(CGPoint.zero, from: text).y }

    /// Goes where the text is now.
    func follow() {
        strip.frame = CGRect(x: 0, y: top, width: bounds.width, height: look.contentHeight)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else {
            return
        }
        let top = top
        look.drawGutter(
            look.rows(from: -top, to: bounds.height - top), left: 0, top: top, height: bounds.height,
            palette: palette, scale: max(1, window?.backingScaleFactor ?? 2), in: cg)
    }
}

private final class NMergeGutterStrip: NSView {
    override var isFlipped: Bool { true }
}

/// One button of a chunk. A click on it leaves the text's selection and focus where they are.
final class NMergeGutterButton: NSButton {
    var onpress: (() -> Void)?

    private var mark: NMergePaneLook.Button?
    private var palette: Palette
    private var area: NSTrackingArea?
    private var isHovered = false {
        didSet {
            if isHovered != oldValue {
                needsDisplay = true
            }
        }
    }

    init(palette: Palette) {
        self.palette = palette
        super.init(frame: .zero)
        title = ""
        isBordered = false
        focusRingType = .none
        target = self
        action = #selector(pressed)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var isFlipped: Bool { true }

    func show(_ mark: NMergePaneLook.Button, title: String, box: CGRect, palette: Palette) {
        self.mark = mark
        self.palette = palette
        toolTip = title
        setAccessibilityLabel(title)
        if frame != box {
            frame = box
            // The chunks before it changed, and it may have left the pointer.
            let pointer = window.map { convert($0.mouseLocationOutsideOfEventStream, from: nil) }
            isHovered = pointer.map(bounds.contains) ?? false
        }
        needsDisplay = true
    }

    @objc private func pressed() {
        onpress?()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext, let mark else {
            return
        }
        NMergePaneLook.draw(
            mark, in: bounds, lit: isHovered || window?.firstResponder === self, palette: palette,
            scale: max(1, window?.backingScaleFactor ?? 2), on: cg)
    }

    // MARK: Pointer and focus

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        guard area == nil else {
            return
        }
        let area = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self,
            userInfo: nil)
        addTrackingArea(area)
        self.area = area
    }

    override func mouseEntered(with event: NSEvent) { isHovered = true }

    override func mouseExited(with event: NSEvent) { isHovered = false }

    override func becomeFirstResponder() -> Bool {
        needsDisplay = true
        return super.becomeFirstResponder()
    }

    override func resignFirstResponder() -> Bool {
        needsDisplay = true
        return super.resignFirstResponder()
    }
}
