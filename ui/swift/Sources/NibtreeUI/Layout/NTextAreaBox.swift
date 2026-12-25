import AppKit
import SwiftUI

/// The text view of a used `NTextArea`. It stays until the view goes, as an input's text field does, and from then on
/// it shows the text also at rest, so the text stays scrolled where the user left it. The canvas draws the rest.
struct NTextAreaBox: NSViewRepresentable {
    let hand: NInputHand
    let text: Binding<String>
    let font: NTypography.FontKey
    let line: NLineBox
    let placeholder: String
    let onFocus: (Bool) -> Void

    func makeNSView(context: Context) -> NTextAreaBoxView {
        let view = NTextAreaBoxView(hand: hand)
        update(view, context.environment)
        return view
    }

    func updateNSView(_ view: NTextAreaBoxView, context: Context) {
        update(view, context.environment)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NTextAreaBoxView, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    static func dismantleNSView(_ view: NTextAreaBoxView, coordinator: ()) {
        view.text.onInput = nil
        view.text.onFocus = nil
    }

    private func update(_ view: NTextAreaBoxView, _ environment: EnvironmentValues) {
        let text = text
        view.text.onInput = { now in
            if now != text.wrappedValue {
                text.wrappedValue = now
            }
        }
        view.text.onFocus = { [weak hand] focus in
            if hand?.passes(focus: focus) ?? true {
                onFocus(focus)
            }
        }
        view.text.setAccessibilityPlaceholderValue(placeholder)
        view.text.show(
            text.wrappedValue, font: NTypography.nsFont(font), line: line,
            color: NSColor(cgColor: environment.nibtreePalette.cgColor(.text)) ?? .labelColor)
        hand.failed = { onFocus(false) }
    }
}

final class NTextAreaBoxView: NSScrollView {
    let text = NTextAreaText()
    private let hand: NInputHand

    init(hand: NInputHand) {
        self.hand = hand
        super.init(frame: .zero)
        borderType = .noBorder
        drawsBackground = false
        automaticallyAdjustsContentInsets = false
        hasVerticalScroller = true
        autohidesScrollers = true
        scrollerStyle = .overlay
        documentView = text
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil {
            hand.attach(text, in: self)
        }
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        text.needsDisplay = true
    }

    override func layout() {
        super.layout()
        // The text is as wide as the box and at least as high, so that a press under its last line is on it too.
        text.minSize = CGSize(width: 0, height: contentSize.height)
        if text.frame.width != contentSize.width || text.frame.height < contentSize.height {
            text.setFrameSize(
                CGSize(width: contentSize.width, height: max(text.frame.height, contentSize.height)))
        }
    }
}

/// The text of a text area: its lines where the canvas draws them, plain, with an undo of its own.
final class NTextAreaText: NSTextView {
    var onInput: ((String) -> Void)?
    var onFocus: ((Bool) -> Void)?
    /// A text view made with a container does not hold its text.
    private let storage = NSTextStorage()
    private let history = UndoManager()
    private var line: NLineBox?

    init() {
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        storage.addLayoutManager(manager)
        manager.addTextContainer(container)
        container.lineFragmentPadding = 0
        container.widthTracksTextView = true
        super.init(frame: .zero, textContainer: container)
        maxSize = CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        isVerticallyResizable = true
        isHorizontallyResizable = false
        autoresizingMask = [.width]
        textContainerInset = .zero
        drawsBackground = false
        isRichText = false
        importsGraphics = false
        usesFontPanel = false
        allowsUndo = true
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = false
        isAutomaticSpellingCorrectionEnabled = false
        history.tells(self, #selector(undone))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var undoManager: UndoManager? { history }

    /// AppKit puts the font's own line at the bottom of a higher one; the canvas centers it, on a whole device pixel.
    override var textContainerOrigin: NSPoint {
        guard let line, let font else {
            return .zero
        }
        let scale = max(1, window?.backingScaleFactor ?? 1)
        let own = NInputMetrics.line(of: font)
        let baseline = line.height - (own.height - own.baseline)
        return NSPoint(x: 0, y: (line.baseline * scale).rounded() / scale - baseline)
    }

    func show(_ text: String, font: NSFont, line: NLineBox, color: NSColor) {
        if font != self.font || line != self.line || color != textColor {
            self.line = line
            let style = NSMutableParagraphStyle()
            style.minimumLineHeight = line.height
            style.maximumLineHeight = line.height
            let look: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
            self.font = font
            textColor = color
            defaultParagraphStyle = style
            typingAttributes = look
            storage.setAttributes(look, range: NSRange(location: 0, length: storage.length))
        }
        // As in a text field: only text set from outside, and never under an input method.
        if string != text, !hasMarkedText() {
            string = text
            history.removeAllActions()
        }
    }

    /// As in a text field: an undo may come without `didChangeText`.
    @objc private func undone() {
        onInput?(string)
    }

    override func didChangeText() {
        super.didChangeText()
        onInput?(string)
    }

    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else {
            return false
        }
        selectedTextAttributes = [.backgroundColor: NSColor.selectedTextBackgroundColor]
        onFocus?(true)
        return true
    }

    override func resignFirstResponder() -> Bool {
        guard super.resignFirstResponder() else {
            return false
        }
        // WebKit shows no selection in a text area without the keyboard.
        selectedTextAttributes = [:]
        if window != nil {
            onFocus?(false)
        }
        return true
    }

    /// Tab leaves the text area, as on the web; Escape is for what is around it.
    override func doCommand(by selector: Selector) {
        switch selector {
        case #selector(insertTab(_:)):
            window?.selectNextKeyView(self)
        case #selector(insertBacktab(_:)):
            window?.selectPreviousKeyView(self)
        case #selector(cancelOperation(_:)):
            nextResponder?.tryToPerform(selector, with: self)
        default:
            super.doCommand(by: selector)
        }
    }
}
