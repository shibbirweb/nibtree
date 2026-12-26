import AppKit
import NibtreeTokens
import SwiftUI

/// The text field of a used `NInput`, or of another field that a canvas draws: one AppKit field that stays until the
/// view goes. Only the text being typed is its own; the canvas draws the box, the placeholder and the text at rest, so
/// nothing moves when the keyboard comes. It takes the room it is offered, with its text between the insets.
struct NInputBox: NSViewRepresentable {
    let hand: NInputHand
    let text: Binding<String>
    let font: NTypography.FontKey
    let line: NLineBox
    let label: String
    var placeholder = ""
    /// Between the box's sides and the text.
    var inset: CGFloat = 0
    /// Escape is the field's own now, before the dialog or popover around it.
    var usesEscape = false
    let onFocus: (Bool) -> Void
    /// Whether the owner used the key.
    var onKey: ((NInputKey) -> Bool)?
    /// The owner's own keys, heard first.
    var onPress: ((NFieldKey) -> Bool)?

    func makeNSView(context: Context) -> NInputBoxView {
        let view = NInputBoxView(frame: .zero)
        update(view, context.environment)
        return view
    }

    func updateNSView(_ view: NInputBoxView, context: Context) {
        update(view, context.environment)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NInputBoxView, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 0, height: line.height))
    }

    static func dismantleNSView(_ view: NInputBoxView, coordinator: ()) {
        view.field.forget()
    }

    private func update(_ view: NInputBoxView, _ environment: EnvironmentValues) {
        let (text, onKey, list) = (text, onKey, environment.nibtreeFieldList)
        let field = view.field
        field.onInput = { now in
            if now != text.wrappedValue {
                text.wrappedValue = now
            }
        }
        field.onFocus = { [weak hand] focus in
            if hand?.passes(focus: focus) ?? true {
                onFocus(focus)
            }
        }
        field.usesEscape = usesEscape
        field.onPress = onPress
        field.onKey = { key in
            if let onKey, onKey(key) {
                return true
            }
            guard case .list(let input) = key else {
                return false
            }
            return list?.core?.fieldInput?(input) ?? false
        }
        field.setAccessibilityLabel(label)
        field.setAccessibilityPlaceholderValue(placeholder)
        field.show(
            text.wrappedValue, font: NTypography.nsFont(font),
            color: environment.nibtreePalette.cgColor(.text))
        view.show(hand: hand, line: line, inset: inset)
        hand.failed = { onFocus(false) }
    }
}

/// The field's box: it puts the field's baseline where the canvas has it, and takes the presses beside the text.
final class NInputBoxView: NSView {
    let field = NInputBoxField(frame: .zero)
    private var hand: NInputHand?
    private var line: NLineBox?
    private var inset: CGFloat = 0
    private var pressed: CGPoint?
    /// It left its window while it had the keyboard.
    private var lostKeyboard = false

    /// AppKit's own space between a text field's edge and its text.
    static let cellInset: CGFloat = 2

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        addSubview(field)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var isFlipped: Bool { true }

    func show(hand: NInputHand, line: NLineBox, inset: CGFloat) {
        if hand !== self.hand {
            self.hand = hand
            if window != nil {
                hand.attach(field, in: self)
            }
        }
        if line != self.line || inset != self.inset {
            self.line = line
            self.inset = inset
            needsLayout = true
        }
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if newWindow == nil {
            // Its removal is not the user leaving the field, which would keep a new name.
            lostKeyboard = field.currentEditor() != nil
            field.isLeaving = true
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else {
            return
        }
        field.isLeaving = false
        hand?.attach(field, in: self)
        if lostKeyboard {
            lostKeyboard = false
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated { self?.tellFocus() }
            }
        }
    }

    private func tellFocus() {
        if field.currentEditor() == nil {
            field.onFocus?(false)
        }
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsLayout = true
    }

    override func layout() {
        super.layout()
        guard let line, let font = field.font else {
            return
        }
        let scale = max(1, window?.backingScaleFactor ?? 1)
        let baseline = (bounds.height - line.height) / 2 + (line.baseline * scale).rounded() / scale
        let own = NInputMetrics.line(of: font)
        field.frame = CGRect(
            x: inset - Self.cellInset, y: baseline - own.baseline,
            width: max(0, bounds.width - 2 * (inset - Self.cellInset)), height: own.height)
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .iBeam)
    }

    // MARK: Presses above, under and beside the text

    override func mouseDown(with event: NSEvent) {
        let spot = convert(event.locationInWindow, from: nil)
        pressed = spot
        hand?.take(.points(from: spot, to: spot))
        if event.clickCount == 2 {
            hand?.editor?.selectWord(nil)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        if let pressed {
            hand?.take(.points(from: pressed, to: convert(event.locationInWindow, from: nil)))
        }
    }

    override func mouseUp(with event: NSEvent) {
        pressed = nil
    }
}

/// How high AppKit's line is in a font, and where its baseline is in it.
@MainActor
enum NInputMetrics {
    private static let manager = NSLayoutManager()

    static func line(of font: NSFont) -> (height: CGFloat, baseline: CGFloat) {
        (manager.defaultLineHeight(for: font).rounded(.up), manager.defaultBaselineOffset(for: font))
    }
}
