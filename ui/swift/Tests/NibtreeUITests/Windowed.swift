import AppKit
import SwiftUI
import Testing

@testable import NibtreeUI

/// Suites that put real windows on screen (clear and off the screens): they run one at a time, as two at once would
/// take the keyboard focus from each other.
@Suite(.serialized)
@MainActor
enum Windowed {}

/// A window that takes keys and presses like the one in front, also when the tests' app is not. Clear, off the screens
/// and the test's own: every event is sent to it, never to the system.
final class FrontWindow: NSWindow {
    /// A click in it works at once, not only after the click that brings it to the front.
    private final class Content<Root: View>: NSHostingView<Root> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    static let size = CGSize(width: 400, height: 300)

    /// AppKit gives a new window's first field the keyboard; the tests start with nothing focused.
    private var isOpening = true

    override var canBecomeKey: Bool { true }
    override var isKeyWindow: Bool { true }

    @discardableResult
    override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        isOpening ? false : super.makeFirstResponder(responder)
    }

    static func showing(_ view: some View) -> FrontWindow {
        LastWords.listen()
        let window = FrontWindow(
            contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.alphaValue = 0
        window.setFrameOrigin(CGPoint(x: -20000, y: -20000))
        window.contentView = Content(
            rootView: view.frame(width: size.width, height: size.height, alignment: .topLeading).nibtreePopovers())
        window.orderFrontRegardless()
        window.contentView?.layoutSubtreeIfNeeded()
        window.isOpening = false
        return window
    }

    func leave() {
        orderOut(nil)
        contentView = nil
    }

    /// The text view that types, if a field has the keyboard.
    var editor: NSTextView? { firstResponder as? NSTextView }

    /// Lets the main queue run until `isDone`, for three seconds at most.
    func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<300 where !isDone() {
            contentView?.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    func settle() async throws {
        try await Task.sleep(for: .milliseconds(200))
    }

    /// A mouse event `x` and `y` from the content's top left.
    func mouse(_ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat, clicks: Int = 1) throws -> NSEvent {
        try #require(
            NSEvent.mouseEvent(
                with: type, location: CGPoint(x: x, y: Self.size.height - y), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: windowNumber, context: nil,
                eventNumber: 0, clickCount: clicks, pressure: type == .leftMouseUp ? 0 : 1))
    }

    func key(_ code: UInt16, _ characters: String = "", _ flags: NSEvent.ModifierFlags = []) throws -> NSEvent {
        try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: flags,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: windowNumber, context: nil,
                characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code))
    }

    /// A press, a drag to each of the other spots, and the release.
    func press(_ spots: CGPoint...) async throws {
        guard let first = spots.first, let last = spots.last else {
            return
        }
        if isOnText(first) {
            // An AppKit text follows the pointer itself, in the app's own queue, and waits for the release there.
            for spot in spots.dropFirst() {
                postEvent(try mouse(.leftMouseDragged, spot.x, spot.y), atStart: false)
            }
            postEvent(try mouse(.leftMouseUp, last.x, last.y), atStart: false)
            sendEvent(try mouse(.leftMouseDown, first.x, first.y))
            try await settle()
            return
        }
        for (index, spot) in spots.enumerated() {
            sendEvent(try mouse(index == 0 ? .leftMouseDown : .leftMouseDragged, spot.x, spot.y))
            try await settle()
        }
        sendEvent(try mouse(.leftMouseUp, last.x, last.y))
        try await settle()
    }

    private func isOnText(_ spot: CGPoint) -> Bool {
        guard let content = contentView, let frame = content.superview else {
            return false
        }
        let hit = content.hitTest(frame.convert(CGPoint(x: spot.x, y: Self.size.height - spot.y), from: nil))
        return hit is NSText || hit is NSTextField
    }
}
