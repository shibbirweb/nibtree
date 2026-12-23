import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// popoverPlace.ts's places and Popover.svelte's sizes.
@Suite("Popover")
struct PopoverTests {
    private let room = CGSize(width: 1000, height: 800)
    private let panel = CGSize(width: 280, height: 100)
    private let trigger = CGRect(x: 500, y: 700, width: 30, height: 24)

    private func look(_ padding: NPopoverPadding, width: NPopoverWidth = .auto) -> NPopoverLook {
        NPopoverLook(placement: .below, align: .start, width: width, padding: padding, textSize: .normal)
    }

    @Test("it lines up the end edge above the trigger")
    func aboveEnd() {
        let corner = NPopoverPlace.corner(of: panel, trigger: trigger, placement: .above, align: .end, room: room)
        #expect(corner == CGPoint(x: 250, y: 598))
    }

    @Test("it lines up the start edge below the trigger")
    func belowStart() {
        let corner = NPopoverPlace.corner(of: panel, trigger: trigger, placement: .below, align: .start, room: room)
        #expect(corner == CGPoint(x: 500, y: 726))
    }

    @Test("it stays inside the window's edges, and starts at the left one when it is wider than the window")
    func inside() {
        let left = CGRect(x: 40, y: 700, width: 30, height: 24)
        let right = CGRect(x: 900, y: 100, width: 30, height: 24)
        #expect(NPopoverPlace.corner(of: panel, trigger: left, placement: .above, align: .end, room: room).x == 8)
        #expect(NPopoverPlace.corner(of: panel, trigger: right, placement: .below, align: .start, room: room).x == 712)
        let narrow = CGSize(width: 200, height: 800)
        #expect(NPopoverPlace.corner(of: panel, trigger: left, placement: .below, align: .start, room: narrow).x == 8)
    }

    @Test("with no room it hangs from the trigger, past any edge")
    func anchored() {
        let left = CGRect(x: 40, y: 700, width: 30, height: 24)
        #expect(NPopoverPlace.corner(of: panel, trigger: left, placement: .below, align: .end).x == -210)
    }

    @Test("the paddings and widths are the tokens', with the border around the padding")
    func sizes() {
        #expect(look(.menu).insets == EdgeInsets(top: 5, leading: 5, bottom: 5, trailing: 5))
        #expect(look(.panel).insets == EdgeInsets(top: 13, leading: 15, bottom: 13, trailing: 15))
        #expect(look(.form).insets == EdgeInsets(top: 13, leading: 13, bottom: 13, trailing: 13))
        #expect(look(.form).gap == 8)
        #expect(look(.panel).gap == 0)
        #expect(look(.menu).points == nil)
        #expect(look(.menu, width: .small).points == 256)
        #expect(look(.menu, width: .medium).points == 300)
        #expect(look(.menu, width: .large).points == 360)
    }
}

extension Windowed {
    /// The panel's room in its stack, and what closes it. The window is the test's own and never on screen.
    @Suite("Popover closing")
    @MainActor
    struct PopoverClosingTests {
        private func makeWindow() -> NSWindow {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            return window
        }

        /// A press `x` and `y` from the top left of the window's content.
        private func press(_ x: CGFloat, _ y: CGFloat, in window: NSWindow) throws -> NSEvent {
            try #require(
                NSEvent.mouseEvent(
                    with: .leftMouseDown, location: CGPoint(x: x, y: 200 - y), modifierFlags: [], timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        }

        private func key(_ code: UInt16, in window: NSWindow) throws -> NSEvent {
            try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "",
                    isARepeat: false, keyCode: code))
        }

        /// A watch over a trigger at the top left and a panel under it, and how it closed (by Escape or not).
        private func makeWatch(in window: NSWindow) -> (watch: NPopoverWatch, closed: Closed) {
            let (watch, closed) = (NPopoverWatch(), Closed())
            watch.trigger = CGRect(x: 0, y: 0, width: 30, height: 20)
            watch.panel = CGRect(x: 0, y: 22, width: 100, height: 60)
            watch.start(in: window, remembering: false) { closed.byEscape.append($0) }
            return (watch, closed)
        }

        @MainActor
        private final class Closed {
            var byEscape: [Bool] = []
        }

        @Test("the panel takes no room: open or closed, the popover is as big as its trigger")
        func room() {
            for open in [false, true] {
                let popover = NPopover(open: .constant(open), label: "Details", width: .large) { _, _ in
                    Color.clear.frame(width: 30, height: 20)
                } content: {
                    Color.clear.frame(height: 300)
                }
                let host = NSHostingController(rootView: popover)
                #expect(host.sizeThatFits(in: CGSize(width: 200, height: 100)) == CGSize(width: 200, height: 20))
            }
        }

        @Test("a press outside closes it and goes on; one on the trigger or the panel does not close it")
        func presses() throws {
            let window = makeWindow()
            let (watch, closed) = makeWatch(in: window)
            defer { watch.stop() }
            let onTrigger = try press(10, 10, in: window)
            let onPanel = try press(90, 70, in: window)
            let outside = try press(200, 150, in: window)
            #expect(watch.passes(onTrigger))
            #expect(watch.passes(onPanel))
            #expect(closed.byEscape.isEmpty)
            #expect(watch.passes(outside))
            #expect(closed.byEscape == [false])
        }

        @Test("Escape closes it and stops there; other keys go on")
        func escape() throws {
            let window = makeWindow()
            let (watch, closed) = makeWatch(in: window)
            defer { watch.stop() }
            let returnKey = try key(36, in: window)
            let escapeKey = try key(53, in: window)
            #expect(watch.passes(returnKey))
            #expect(closed.byEscape.isEmpty)
            #expect(!watch.passes(escapeKey))
            #expect(closed.byEscape == [true])
        }

        @Test("events of another window, or after it closed, are not its own")
        func others() throws {
            let (window, other) = (makeWindow(), makeWindow())
            let (watch, closed) = makeWatch(in: window)
            let otherKey = try key(53, in: other)
            let otherPress = try press(200, 150, in: other)
            let lateKey = try key(53, in: window)
            #expect(watch.passes(otherKey))
            #expect(watch.passes(otherPress))
            watch.stop()
            #expect(watch.passes(lateKey))
            #expect(closed.byEscape.isEmpty)
        }
    }
}
