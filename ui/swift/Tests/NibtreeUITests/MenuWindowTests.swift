import AppKit
import SwiftUI
import Testing

@testable import NibtreeUI

extension Windowed {
    /// Which window a menu listens to. A right click opens one also in a window behind.
    @Suite("Menu's window", .timeLimit(.minutes(1)))
    @MainActor
    struct MenuWindowTests {
        private func makeWindow() -> NSWindow {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            return window
        }

        @Test("each menu listens to the window it is in, not to the one with the keyboard")
        func ownWindow() async throws {
            let (front, behind) = (makeWindow(), makeWindow())
            front.makeKeyAndOrderFront(nil)
            let items = [NMenuItem.command(NMenuCommand(label: "Copy") {})]
            for window in [behind, front] {
                let watch = NMenuWatch()
                let menu = NMenu(items: items, x: 0, y: 0) { _, _ in }.watched(by: watch)
                window.contentView = NSHostingView(rootView: menu.frame(width: 300, height: 200))
                for _ in 0..<200 where !watch.isRunning {
                    window.contentView?.layoutSubtreeIfNeeded()
                    try await Task.sleep(for: .milliseconds(10))
                }
                #expect(watch.isRunning)
                #expect(watch.window === window)
                window.contentView = nil
                watch.stop()
            }
            front.close()
        }
    }
}
