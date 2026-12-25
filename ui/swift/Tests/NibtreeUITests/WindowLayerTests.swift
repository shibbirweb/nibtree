import AppKit
import SwiftUI
import Testing

@testable import NibtreeUI

/// WindowLayer.svelte's box and its `returnFocus`, which the parity pictures cannot show. The windows are the tests'
/// own and never on screen.
extension Windowed {
    @Suite("WindowLayer")
    @MainActor
    struct WindowLayerTests {
        private let room = CGSize(width: 400, height: 300)

        private func size(_ view: some View) -> CGSize {
            NSHostingController(rootView: view).sizeThatFits(in: room)
        }

        /// A window with two text fields.
        private func fields() -> (window: NSWindow, first: NSTextField, second: NSTextField) {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 100), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            let first = NSTextField(frame: CGRect(x: 0, y: 0, width: 200, height: 24))
            let second = NSTextField(frame: CGRect(x: 0, y: 40, width: 200, height: 24))
            window.contentView?.addSubview(first)
            window.contentView?.addSubview(second)
            return (window, first, second)
        }

        @Test("it takes the whole room, whether its content is small, empty or too big")
        func fills() {
            #expect(size(NWindowLayer(label: "Merge") { Color.clear.frame(width: 20, height: 20) }) == room)
            #expect(size(NWindowLayer(label: "Merge") { EmptyView() }) == room)
            #expect(size(NWindowLayer(label: "Merge") { Color.clear.frame(width: 900, height: 900) }) == room)
        }

        @Test("the keyboard goes back to the field that had it")
        func givesBack() {
            let (window, first, second) = fields()
            window.makeFirstResponder(first)
            let keyboard = NWindowLayerFocus()
            keyboard.remember(in: window)
            window.makeFirstResponder(second)
            #expect(second.currentEditor() != nil)
            keyboard.giveBack()
            #expect(first.currentEditor() != nil)
            #expect(second.currentEditor() == nil)
        }

        @Test("a field that left the window does not get it back")
        func gone() {
            let (window, first, second) = fields()
            window.makeFirstResponder(first)
            let keyboard = NWindowLayerFocus()
            keyboard.remember(in: window)
            window.makeFirstResponder(second)
            first.removeFromSuperview()
            keyboard.giveBack()
            #expect(second.currentEditor() != nil)
        }

        @Test("with no window, or nothing focused in it, there is nothing to give back")
        func nothing() {
            let (window, first, _) = fields()
            let keyboard = NWindowLayerFocus()
            keyboard.remember(in: nil)
            keyboard.giveBack()
            window.makeFirstResponder(nil)
            keyboard.remember(in: window)
            window.makeFirstResponder(first)
            keyboard.giveBack()
            #expect(first.currentEditor() != nil)
        }
    }
}
