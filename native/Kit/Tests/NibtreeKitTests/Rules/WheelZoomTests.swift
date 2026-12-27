import Testing

@testable import NibtreeKit

/// `src/lib/editor/wheelZoom.test.ts`.
@Suite("The size of code by the wheel")
struct WheelZoomTests {
    @Test("up is larger and down is smaller")
    func ways() {
        var zoom = WheelZoom()
        #expect(zoom.size(from: 13, distance: -100) == 14)
        #expect(zoom.size(from: 14, distance: 100) == 13)
    }

    @Test("small distances add up")
    func small() {
        var zoom = WheelZoom()
        #expect(zoom.size(from: 13, distance: -20) == 13)
        #expect(zoom.size(from: 13, distance: -20) == 13)
        #expect(zoom.size(from: 13, distance: -20) == 13.5)
    }

    @Test("a line is about 40 points")
    func lines() {
        var zoom = WheelZoom()
        #expect(zoom.size(from: 13, distance: -3, isInLines: true) == 14)
    }

    @Test("it stops at the smallest and the largest size, and does not wind up there")
    func limits() {
        var zoom = WheelZoom()
        #expect(zoom.size(from: 19.5, distance: -1000) == 20)
        #expect(zoom.size(from: 20, distance: 50) == 19.5)
        #expect(zoom.size(from: 10, distance: 1000) == 10)
    }

    @Test("Zoom In and Zoom Out go one point, to a half, within the sizes")
    func steps() {
        #expect(WheelZoom.stepped(12.5, by: 1) == 13.5)
        #expect(WheelZoom.stepped(12.5, by: -1) == 11.5)
        #expect(WheelZoom.stepped(13.25, by: 1) == 14.5)
        #expect(WheelZoom.stepped(20, by: 1) == 20)
        #expect(WheelZoom.stepped(10, by: -1) == 10)
    }
}
