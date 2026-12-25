import AppKit
import NibtreeTokens

/// The live terminal: draws the lines in view, and has its size and its scroll bar. The pointer is in
/// `NTerminalSurfacePointer.swift`, the keys are in `NTerminalSurfaceInput.swift`.
final class NTerminalSurfaceView: NSView, NTerminalSurface {
    private static let sliderStays = Duration.milliseconds(500)

    let terminal: NTerminal
    var palette: Palette {
        didSet {
            terminal.palette = palette
            needsDisplay = true
        }
    }
    var textSize: NTerminalTextSize {
        didSet {
            refit()
        }
    }
    var ligatures = false {
        didSet {
            if ligatures != oldValue {
                refit()
            }
        }
    }
    /// Words of an input method that are not typed yet.
    var marked = "" {
        didSet {
            needsDisplay = true
        }
    }

    var metrics: NTerminalMetrics
    var isPointed = false
    private var sliderHides: Task<Void, Never>?
    /// Where on the slider it was grabbed.
    var grabbed: CGFloat?
    /// What a drag goes on selecting: words after a double click, lines after a triple one.
    var pressed: NTerminalSelection?
    var clicks = 1
    /// The button the program heard go down.
    var reported: Int?
    var lastCell: (column: Int, row: Int) = (-1, -1)
    /// Scrolled less than a line so far.
    private var wheel: CGFloat = 0

    init(terminal: NTerminal, palette: Palette, textSize: NTerminalTextSize) {
        self.terminal = terminal
        self.palette = palette
        self.textSize = textSize
        metrics = NTerminalMetrics(fontSize: terminal.fontSize ?? textSize.points, ligatures: false)
        super.init(frame: .zero)
        clipsToBounds = true
        focusRingType = .none
        terminal.palette = palette
        terminal.surface = self
        setAccessibilityElement(true)
        setAccessibilityRole(.textArea)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    /// The view is gone; its terminal may live on in another one.
    func close() {
        sliderHides?.cancel()
        if terminal.surface === self {
            terminal.surface = nil
            terminal.oninput = nil
            terminal.onresize = nil
        }
        removeFromSuperview()
    }

    // MARK: Drawing

    var isFocused: Bool { window?.isKeyWindow == true && window?.firstResponder === self }

    var look: NTerminalViewLook {
        NTerminalViewLook(
            core: terminal.core, metrics: metrics, palette: palette, first: terminal.first,
            selection: terminal.selection, isFocused: isFocused, marked: marked)
    }

    func changed() {
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else {
            return
        }
        look.draw(size: bounds.size, scale: max(1, window?.backingScaleFactor ?? 2), in: cg)
        if isPointed || sliderHides != nil || grabbed != nil, let slider {
            cg.setFillColor(palette.cgColor(grabbed == nil ? .termScrollbar : .termScrollbarHover))
            cg.fill(slider)
        }
    }

    // MARK: Size

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsLayout = true
    }

    override func layout() {
        super.layout()
        fit()
        tellSizeLater()
    }

    func fit() {
        terminal.fit(bounds.size, metrics: metrics)
        needsDisplay = true
    }

    /// For another font.
    func refit() {
        metrics = NTerminalMetrics(fontSize: terminal.fontSize ?? textSize.points, ligatures: ligatures)
        fit()
        tellSizeLater()
    }

    /// The app's handler may change its state, which a layout under way must not do.
    private func tellSizeLater() {
        Task { @MainActor [weak self] in
            self?.terminal.tellSize()
        }
    }

    // MARK: The scroll bar

    var slider: CGRect? {
        let grid = terminal.core.grid
        return NTerminalPlan.slider(
            first: terminal.first, rows: grid.rows, lines: grid.lines.count, height: bounds.height
        ).map { span in
            CGRect(
                x: bounds.width - NTerminalPlan.scrollBar, y: span.lowerBound, width: NTerminalPlan.scrollBar,
                height: span.upperBound - span.lowerBound)
        }
    }

    func scroll(to line: Int) {
        terminal.scroll(to: line)
        sliderHides?.cancel()
        sliderHides = Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.sliderStays)
            guard !Task.isCancelled else {
                return
            }
            self?.sliderHides = nil
            self?.needsDisplay = true
        }
        needsDisplay = true
    }

    /// Up is less than 0.
    func scroll(by lines: Int) {
        scroll(to: terminal.first + lines)
    }

    override func scrollWheel(with event: NSEvent) {
        let height = metrics.cellHeight
        wheel += event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : height)
        let lines = Int(wheel / height)
        guard lines != 0 else {
            return
        }
        wheel -= CGFloat(lines) * height
        if terminal.core.modes.mouse != .none, terminal.core.modes.mouse != .presses {
            for _ in 0..<abs(lines) {
                report(lines > 0 ? .wheelUp : .wheelDown, button: 0, event)
            }
        } else if terminal.core.isAlternate {
            // A full-screen program has no lines above it: it gets arrow keys, as from xterm.
            let key = lines > 0 ? NTerminalKey.up : .down
            let text = key.text([], applicationCursor: terminal.core.modes.applicationCursor)
            terminal.oninput?(String(repeating: text, count: abs(lines)))
        } else {
            scroll(by: -lines)
        }
    }
}
