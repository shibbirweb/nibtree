import AppKit
import SwiftUI

/// A terminal's AppKit view that can join ligatures (=>, !=) in fonts that have them. A view with this, put in the
/// element of an `NTerminalScreen`, gets the screen's `ligatures`: the web's CSS reaches into xterm's rows, which
/// SwiftUI cannot do.
@MainActor
public protocol NTerminalSurface: NSView {
    var ligatures: Bool { get set }
}

/// The element the app opens its terminal in, inside the screen's padding.
struct NTerminalScreenMount: NSViewRepresentable {
    let ligatures: Bool
    let hidden: Bool
    /// The failed message is over the terminal.
    let covered: Bool
    let onready: NElementView.Ready

    func makeNSView(context: Context) -> NTerminalScreenElement {
        let view = NTerminalScreenElement(onready: onready)
        // Like xterm's `height: 100%`.
        view.stretches = true
        update(view)
        return view
    }

    func updateNSView(_ view: NTerminalScreenElement, context: Context) {
        update(view)
    }

    private func update(_ view: NTerminalScreenElement) {
        view.ligatures = ligatures
        view.isCovered = covered
        view.isHidden = hidden
    }

    /// The room on offer, or with none (a hidden screen) the room the terminal had.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NTerminalScreenElement, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: nsView.extent)
    }

    static func dismantleNSView(_ view: NTerminalScreenElement, coordinator: ()) {
        view.close()
    }
}

final class NTerminalScreenElement: NElementView {
    /// Clicks are the failed message's, but the terminal keeps the keyboard.
    var isCovered = false
    var ligatures = false {
        didSet {
            if ligatures != oldValue {
                for view in subviews {
                    tell(view)
                }
            }
        }
    }

    private func tell(_ view: NSView) {
        if let surface = view as? any NTerminalSurface {
            surface.ligatures = ligatures
        }
    }

    override func didAddSubview(_ subview: NSView) {
        super.didAddSubview(subview)
        tell(subview)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        isCovered ? nil : super.hitTest(point)
    }
}

/// Hears when the terminal, or a field over it such as a find bar's, gets the keyboard. The pointer never meets it.
struct NTerminalScreenFocus: NSViewRepresentable {
    let onfocusin: () -> Void

    func makeNSView(context: Context) -> NTerminalScreenFocusView {
        NTerminalScreenFocusView()
    }

    func updateNSView(_ view: NTerminalScreenFocusView, context: Context) {
        view.onfocusin = onfocusin
    }

    static func dismantleNSView(_ view: NTerminalScreenFocusView, coordinator: ()) {
        view.stop()
    }
}

final class NTerminalScreenFocusView: NSView {
    var onfocusin: (() -> Void)?
    private var watch: NSKeyValueObservation?
    /// The dialog or popover the screen itself is in, if any; one that opens later is over the screen.
    private weak var under: AnyObject?
    private var waiting = false

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stop()
        guard let window else {
            return
        }
        under = NOpenLayers.top(in: window)
        watch = window.observe(\.firstResponder) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.moved() }
        }
    }

    func stop() {
        watch?.invalidate()
        watch = nil
    }

    /// Told on a later turn of the main queue: the keyboard can move while SwiftUI updates its views, and the app's
    /// handler changes its state. A text field and its editor get the keyboard one after the other: one call.
    private func moved() {
        guard !waiting else {
            return
        }
        waiting = true
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.tell() }
        }
    }

    private func tell() {
        waiting = false
        if holdsKeyboard {
            onfocusin?()
        }
    }

    /// Whether what has the keyboard is on the screen: in the element, or over it with nothing opened above.
    var holdsKeyboard: Bool {
        guard let window, NOpenLayers.top(in: window) === under, var holder = window.firstResponder as? NSView
        else {
            return false
        }
        if let editor = holder as? NSTextView, editor.isFieldEditor, let field = editor.delegate as? NSView {
            holder = field
        }
        // A view around the screen, such as the window's content, is not on it.
        guard !isDescendant(of: holder) else {
            return false
        }
        let box = convert(holder.bounds, from: holder)
        return bounds.contains(CGPoint(x: box.midX, y: box.midY))
    }
}
