import AppKit
import SwiftUI
import Testing

@testable import NibtreeUI

/// An input nobody used costs one drawing. What it does once used is in `InputWindowTests`.
@Suite("Input")
@MainActor
struct InputTests {
    private func window(_ view: some View) -> NSWindow {
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 300, height: 80), styleMask: [.titled], backing: .buffered,
            defer: false)
        window.contentView = NSHostingView(rootView: view.frame(width: 300, height: 80))
        window.contentView?.layoutSubtreeIfNeeded()
        return window
    }

    private func hasTextField(_ view: NSView) -> Bool {
        view is NSTextField || view.subviews.contains { hasTextField($0) }
    }

    private func settle() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
    }

    @Test("an input at rest is a drawing, with no AppKit text field")
    func rests() {
        let window = window(NInput(value: .constant("main")))
        settle()
        #expect(!hasTextField(window.contentView!))
    }
}
