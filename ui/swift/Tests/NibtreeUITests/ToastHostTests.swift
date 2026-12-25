import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// toastModel.ts's times and ToastHost.svelte's column.
@Suite("ToastHost")
struct ToastHostTests {
    private let room = CGSize(width: 1000, height: 600)

    @Test("errors stay longest, and a toast with a link stays longer than a plain one")
    func timeout() {
        #expect(NToastItem.timeout(.error) == .milliseconds(9000))
        #expect(NToastItem.timeout(.warning) == .milliseconds(6000))
        #expect(NToastItem.timeout(.success) == .milliseconds(3500))
        #expect(NToastItem.timeout(.info) == .milliseconds(3500))
        #expect(NToastItem.timeout(.success, hasAction: true) == .milliseconds(8000))
        #expect(NToastItem.timeout(.error, hasAction: true) == .milliseconds(9000))
    }

    @Test("no toasts take no place")
    func empty() {
        #expect(NToastHostLook.spots([], in: room).isEmpty)
    }

    @Test("one toast sits in the bottom right corner, inset by the tokens")
    func corner() {
        let spots = NToastHostLook.spots([CGSize(width: 300, height: 40)], in: room)
        #expect(
            spots == [
                CGPoint(
                    x: 1000 - GMToastTokens.offsetRight - 300, y: 600 - GMToastTokens.offsetBottom - 40)
            ])
    }

    @Test("the newest is at the bottom, the older ones above it by the gap, their right edges in line")
    func column() {
        let sizes = [CGSize(width: 300, height: 80), CGSize(width: 200, height: 40)]
        let spots = NToastHostLook.spots(sizes, in: room)
        #expect(spots.count == 2)
        #expect(spots[1].y + 40 == 600 - GMToastTokens.offsetBottom)
        #expect(spots[0].y + 80 + GMToastTokens.gap == spots[1].y)
        #expect(spots[0].x + 300 == spots[1].x + 200)
    }

    @Test("toasts taller than the window go off its top, and the newest stays in place")
    func overflow() {
        let spots = NToastHostLook.spots(Array(repeating: CGSize(width: 300, height: 200), count: 4), in: room)
        #expect(spots[0].y < 0)
        #expect(spots[3].y + 200 == 600 - GMToastTokens.offsetBottom)
    }

    @Test("a toast may be as wide as the window less the inset on both sides, never less than nothing")
    func offer() {
        #expect(NToastHostLook.offer(1000) == 1000 - 2 * GMToastTokens.offsetRight)
        #expect(NToastHostLook.offer(50) == 0)
    }
}
