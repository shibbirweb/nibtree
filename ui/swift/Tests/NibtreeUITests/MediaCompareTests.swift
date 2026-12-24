import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// NMediaCompare: the shared zoom, scrolling in step, its heads and the room it takes.
@Suite("MediaCompare")
@MainActor
struct MediaCompareTests {
    private func image(_ label: String, width: Int, height: Int, info: String = "") -> NCompareSide {
        let svg = """
            <svg xmlns="http://www.w3.org/2000/svg" width="\(width)" height="\(height)"><rect width="9"/></svg>
            """
        let src = "data:image/svg+xml;base64," + Data(svg.utf8).base64EncodedString()
        return NCompareSide(label, kind: .image, src: src, info: info)
    }

    private func look(_ old: NCompareSide, _ new: NCompareSide) -> NMediaCompareLook {
        let sides = [old, new]
        return NMediaCompareLook(
            sides: sides, naturals: sides.map { $0.hasImage ? NCanvasImage.load($0.src).natural : nil })
    }

    private func scrolled(_ x: CGFloat, _ y: CGFloat, page: CGSize) -> NZoom.Scrolled {
        NZoom.Scrolled(seen: CGRect(x: x, y: y, width: 100, height: 100), page: page)
    }

    @Test("the other side scrolls to the same place, in proportion to how far it goes")
    func synced() {
        let from = scrolled(50, 100, page: CGSize(width: 200, height: 300))
        let to = scrolled(0, 0, page: CGSize(width: 400, height: 200))
        #expect(NZoom.syncedScroll(from: from, to: to) == CGPoint(x: 150, y: 50))
        let still = scrolled(0, 0, page: CGSize(width: 100, height: 100))
        #expect(NZoom.syncedScroll(from: from, to: still) == .zero)
        #expect(NZoom.syncedScroll(from: still, to: to) == .zero)
        let past = scrolled(500, -20, page: CGSize(width: 200, height: 300))
        #expect(NZoom.syncedScroll(from: past, to: to) == CGPoint(x: 300, y: 0))
    }

    @Test("both images get the smaller fit, in the smaller side's box")
    func fitted() {
        let both = look(image("Old", width: 100, height: 50), image("New", width: 400, height: 100))
        // The second side: half of 466, less its line and the padding on both sides, is 200.
        #expect(both.fitted(CGSize(width: 466, height: 600)) == 0.5)
        #expect(both.fitted(CGSize(width: 2000, height: 600)) == 1)
    }

    @Test("a single image keeps its real size, as on the web")
    func single() {
        let added = look(NCompareSide("Old", kind: .none), image("New", width: 4000, height: 100))
        #expect(!added.fitsBoth)
        #expect(added.hasBar)
        #expect(added.fitted(CGSize(width: 400, height: 300)) == 1)
    }

    @Test("an image's info starts with its dimensions, and a side without a file has a message")
    func words() {
        let made = look(image("Old", width: 40, height: 20, info: "2 KB"), NCompareSide("New", kind: .pdf))
        #expect(made.sides[0].info?.text == "40 x 20 px, 2 KB")
        #expect(made.sides[0].message == nil)
        #expect(made.sides[1].info == nil)
        #expect(made.sides[1].message?.text == "")
        #expect(made.spoken == "Old, 40 x 20 px, 2 KB; New")
    }

    @Test("the info stands at the head's end and the label gets what is left")
    func head() {
        let padding = GMMediaViewTokens.headPaddingX
        let wide = NMediaCompareLook.head(column: 200, info: 50)
        #expect(wide.label == 200 - 2 * padding - 50 - GMMediaViewTokens.headGap)
        #expect(wide.info == 200 - padding - 50)
        #expect(NMediaCompareLook.head(column: 200, info: nil).label == 200 - 2 * padding)
        #expect(NMediaCompareLook.head(column: 60, info: 50).label == 0)
    }

    @Test("the bar shows only for images, and the sides split the width with a line between")
    func columns() {
        let none = look(NCompareSide("Old", kind: .none), NCompareSide("New", kind: .none))
        #expect(none.barHeight == 0)
        #expect(none.body(0, in: CGSize(width: 300, height: 100)) == CGRect(x: 0, y: 24, width: 150, height: 76))
        #expect(none.body(1, in: CGSize(width: 300, height: 100)) == CGRect(x: 151, y: 24, width: 149, height: 76))
        #expect(look(image("Old", width: 9, height: 9), NCompareSide("New", kind: .none)).barHeight == 31)
    }

    @Test("it fills its room, and without a height is as high as its larger side")
    func room() {
        let sides = (image("Old", width: 40, height: 20), image("New", width: 60, height: 80))
        let box = CGSize(width: 400, height: 300)
        #expect(NSHostingController(rootView: NMediaCompare(sides: sides)).sizeThatFits(in: box) == box)
        let made = look(sides.0, sides.1)
        #expect(made.size(width: 400, height: nil, zoom: nil) == CGSize(width: 400, height: made.top + 112))
        #expect(made.size(width: 400, height: nil, zoom: 2) == CGSize(width: 400, height: made.top + 192))
    }
}
