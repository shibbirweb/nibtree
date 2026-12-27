import AppKit

/// The look of a code editor's carets: ui/web `editor/cursorStyle.ts`.
public struct NCodeCursor: Hashable, Sendable {
    public enum Shape: String, CaseIterable, Sendable {
        case line, lineThin, block, blockOutline, underline, underlineThin
    }

    public enum Blinking: String, CaseIterable, Sendable {
        case blink, smooth, phase, expand, solid
    }

    public var shape = Shape.line
    /// Of the shape `line`, in points.
    public var width: CGFloat = 2
    public var blinking = Blinking.blink
    /// It glides to its new place.
    public var glides = false
    /// How far it reaches above and below the letters.
    public var extraTop: CGFloat = 0
    public var extraBottom: CGFloat = 0

    public init() {}

    /// Its box for a place between two letters. A line is in the middle of the gap; the others are as wide as a letter,
    /// also on a tab or at the end of a line.
    func frame(x: CGFloat, top: CGFloat, height: CGFloat, letter: CGFloat, scale: CGFloat) -> CGRect {
        let wide: (left: CGFloat, width: CGFloat) =
            switch shape {
            case .line: (x - width / 2, width)
            case .lineThin: (x - 0.5, 1)
            case .block, .blockOutline, .underline, .underlineThin: (x, letter)
            }
        let left = (wide.left * scale).rounded() / scale
        return CGRect(x: left, y: top - extraTop, width: wide.width, height: height + extraTop + extraBottom)
            .onPixels(scale)
    }

    /// The parts of `box` that are filled, and how strongly. A block lets its letter show through.
    func fills(in box: CGRect) -> (parts: [CGRect], share: CGFloat) {
        switch shape {
        case .line, .lineThin: return ([box], 1)
        case .block: return ([box], 0.55)
        case .blockOutline:
            let inside = box.insetBy(dx: 1, dy: 1)
            return (
                [
                    CGRect(x: box.minX, y: box.minY, width: box.width, height: 1),
                    CGRect(x: box.minX, y: inside.maxY, width: box.width, height: 1),
                    CGRect(x: box.minX, y: inside.minY, width: 1, height: inside.height),
                    CGRect(x: inside.maxX, y: inside.minY, width: 1, height: inside.height),
                ], 1
            )
        case .underline, .underlineThin:
            let height: CGFloat = shape == .underline ? 2 : 1
            return ([CGRect(x: box.minX, y: box.maxY - height, width: box.width, height: height)], 1)
        }
    }

    /// One cycle of the web's blink, `BLINK_MS`.
    static let cycle: TimeInterval = 1.2

    /// What makes it blink, from its first moment, in which it shows; nil for one that does not. The window server
    /// plays it, so the app has nothing to do.
    func animation(height: CGFloat) -> CAAnimation? {
        let animation: CAKeyframeAnimation
        switch blinking {
        case .solid: return nil
        case .blink:
            animation = CAKeyframeAnimation(keyPath: "opacity")
            animation.calculationMode = .discrete
            (animation.values, animation.keyTimes) = ([1, 0], [0, 0.5, 1])
            animation.duration = Self.cycle
        case .smooth: animation = Self.fade(until: 0.6)
        case .phase: animation = Self.fade(until: 0.9)
        case .expand:
            animation = Self.eased(CAKeyframeAnimation(keyPath: "transform"), until: 0.8)
            // It shrinks to its middle, and the layer's own origin is a corner.
            let flat = CATransform3DScale(CATransform3DMakeTranslation(0, height / 2, 0), 1, 0.001, 1)
            let (from, to) = (CATransform3DIdentity, CATransform3DTranslate(flat, 0, -height / 2, 0))
            animation.values = [from, from, to, to].map { NSValue(caTransform3D: $0) }
        }
        animation.repeatCount = .infinity
        return animation
    }

    private static func fade(until end: Double) -> CAKeyframeAnimation {
        let animation = eased(CAKeyframeAnimation(keyPath: "opacity"), until: end)
        animation.values = [1, 1, 0, 0]
        return animation
    }

    /// There in half a cycle and back in the other.
    private static func eased(_ animation: CAKeyframeAnimation, until end: Double) -> CAKeyframeAnimation {
        animation.keyTimes = [0, 0.2, NSNumber(value: end), 1]
        animation.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: 3)
        animation.duration = cycle / 2
        animation.autoreverses = true
        return animation
    }
}

/// One caret over the text. A view of its own, so that it blinks and glides without the text being drawn again.
final class NCodeCaretView: NSView {
    private var cursor = NCodeCursor()
    private var color = CGColor.black

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var isFlipped: Bool { true }

    /// The mouse is for the text.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// `isAnew` starts the blink again, with the caret to be seen.
    func show(_ cursor: NCodeCursor, color: CGColor, in box: CGRect, isAnew: Bool) {
        if cursor != self.cursor || color != self.color || box.size != frame.size {
            (self.cursor, self.color) = (cursor, color)
            needsDisplay = true
        }
        let last = isHidden || frame.isEmpty ? nil : layer?.presentation()?.position
        isHidden = false
        frame = box
        guard isAnew, let layer else {
            return
        }
        layer.removeAnimation(forKey: "blink")
        if let blink = cursor.animation(height: box.height) {
            layer.add(blink, forKey: "blink")
        }
        if cursor.glides, let last, last != layer.position {
            let glide = CABasicAnimation(keyPath: "position")
            (glide.fromValue, glide.duration) = (NSValue(point: last), 0.08)
            glide.timingFunction = CAMediaTimingFunction(name: .easeOut)
            layer.add(glide, forKey: "glide")
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else {
            return
        }
        let (parts, share) = cursor.fills(in: bounds)
        cg.setFillColor(NCodeEditorText.share(share, of: color))
        cg.fill(parts)
    }
}
