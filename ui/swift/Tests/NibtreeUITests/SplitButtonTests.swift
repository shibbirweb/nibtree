import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// SplitButton.svelte's rules over Button.svelte's.
@Suite("SplitButton")
@MainActor
struct SplitButtonTests {
    private func look(
        _ variant: NSplitButtonVariant = .primary, _ size: NSplitButtonSize = .normal, icon: GMIconName? = nil
    ) -> NSplitButtonLook {
        NSplitButtonLook(text: "Commit", variant: variant, size: size, icon: icon)
    }

    @Test("the halves are square where they meet, and the arrow is a medium chevron with its own padding")
    func halves() {
        let split = look(icon: .check)
        #expect(split.main.joined == .trailing)
        #expect(split.arrow.joined == .leading)
        #expect(split.main.icon == .check)
        #expect(split.main.paddingX == GMButtonTokens.paddingX)
        #expect(split.arrow.icon == .chevronDown)
        #expect(split.arrow.leadPoints == GMIconSize.medium)
        #expect(split.arrow.paddingX == GMSplitButtonTokens.arrowPaddingX)
    }

    @Test("both halves have the size's height and the variant's colors, and the arrow's padding stays when small")
    func presets() {
        let small = look(.default, .small)
        #expect(small.main.height == GMButtonTokens.heightSmall)
        #expect(small.arrow.height == GMButtonTokens.heightSmall)
        #expect(small.main.paddingX == GMButtonTokens.paddingXSmall)
        #expect(small.arrow.paddingX == GMSplitButtonTokens.arrowPaddingX)
        #expect(small.main.colors.background == .panel)
        #expect(small.arrow.colors.background == .panel)
        #expect(look().main.colors.background == .accent)
        #expect(look().arrow.colors.background == .accent)
    }

    @Test("it is as wide as its halves and the point between them, and a column's whole width when stretched")
    func size() {
        let split = look()
        let halves = [split.main, split.arrow].map { $0.naturalWidth(content: $0.parts(label: nil).width) }
        let natural = halves[0] + 1 + halves[1]
        let button = NSplitButton("Commit", items: [], menuLabel: "More") {}
        let host = NSHostingController(rootView: button)
        let narrow = host.sizeThatFits(in: CGSize(width: 10, height: 100))
        let wide = host.sizeThatFits(in: CGSize(width: 400, height: 100))
        #expect(abs(narrow.width - natural) <= 1)
        #expect(narrow.height == GMButtonTokens.height)
        #expect(wide == CGSize(width: 400, height: GMButtonTokens.height))
    }
}

extension Windowed {
    /// The click that closes the menu again. The window is the test's own and never on screen.
    @Suite("SplitButton menu")
    @MainActor
    struct SplitButtonMenuTests {
        @MainActor
        private final class Heard {
            var left = 0
        }

        private func press(_ type: NSEvent.EventType, in window: NSWindow) throws -> NSEvent {
            try #require(
                NSEvent.mouseEvent(
                    with: type, location: CGPoint(x: 210, y: 190), modifierFlags: [], timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        }

        @Test("a click on the menu's own button is left to the button; a right click there closes the menu")
        func trigger() throws {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            let (watch, heard) = (NMenuWatch(), Heard())
            watch.trigger = CGRect(x: 200, y: 0, width: 25, height: 28)
            watch.start(in: window, onKey: { _ in }, onLeave: { heard.left += 1 })
            defer { watch.stop() }
            let click = try press(.leftMouseDown, in: window)
            let rightClick = try press(.rightMouseDown, in: window)
            #expect(watch.passes(click))
            #expect(heard.left == 0)
            #expect(watch.passes(rightClick))
            #expect(heard.left == 1)
        }
    }
}
