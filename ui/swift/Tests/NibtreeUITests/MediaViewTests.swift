import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// NMediaView: its words, how its bar wraps, the fitting zoom and the room it takes.
@Suite("MediaView")
@MainActor
struct MediaViewTests {
    private static let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="400" height="200"><rect width="400" height="200"/></svg>
        """
    private static let src = "data:image/svg+xml;base64," + Data(svg.utf8).base64EncodedString()

    private func size(_ view: some View, in room: CGSize) -> CGSize {
        NSHostingController(rootView: view).sizeThatFits(in: room)
    }

    @Test("the info is the image's dimensions, then the caller's words")
    func info() {
        let natural = CGSize(width: 400, height: 200)
        #expect(NZoom.mediaInfo(natural, "18 KB") == "400 x 200 px, 18 KB")
        #expect(NZoom.mediaInfo(natural, "") == "400 x 200 px")
        #expect(NZoom.mediaInfo(nil, "18 KB") == "18 KB")
        #expect(NZoom.mediaInfo(nil, "") == "")
    }

    @Test("items break onto a new line once they do not fit, a too wide one on its own")
    func lines() {
        #expect(NFlowLines.lines([10, 20, 30], gap: 4, room: 68) == [0..<3])
        #expect(NFlowLines.lines([10, 20, 30], gap: 4, room: 67) == [0..<2, 2..<3])
        #expect(NFlowLines.lines([10, 90, 10], gap: 4, room: 50) == [0..<1, 1..<2, 2..<3])
        #expect(NFlowLines.lines([], gap: 4, room: 50).isEmpty)
        #expect(NFlowLines.length(0..<3, [10, 20, 30], gap: 4) == 68)
        #expect(NFlowLines.length(1..<2, [10, 20, 30], gap: 4) == 20)
    }

    @Test("an image fits under the bar with the padding around it, and is never enlarged")
    func fitted() {
        let natural = CGSize(width: 400, height: 200)
        #expect(NMediaViewLook.fitted(natural, room: CGSize(width: 232, height: 600), barHeight: 28) == 0.5)
        #expect(NMediaViewLook.fitted(natural, room: CGSize(width: 900, height: 110), barHeight: 28) == 0.25)
        #expect(NMediaViewLook.fitted(natural, room: CGSize(width: 900, height: 600), barHeight: 28) == 1)
    }

    @Test("without a height it is as high as the bar and the image at its zoom")
    func room() {
        let natural = CGSize(width: 400, height: 200)
        let room = { (zoom: Double?, width: CGFloat?, height: CGFloat?) in
            NMediaViewLook.room(natural, zoom: zoom, barHeight: 28, width: width, height: height)
        }
        #expect(room(nil, nil, nil) == CGSize(width: 432, height: 260))
        #expect(room(nil, 232, nil) == CGSize(width: 232, height: 160))
        #expect(room(2, 232, nil) == CGSize(width: 232, height: 460))
        #expect(room(nil, 300, 90) == CGSize(width: 300, height: 90))
    }

    @Test("it fills its room, whatever it shows")
    func fills() {
        let box = CGSize(width: 300, height: 200)
        #expect(size(NMediaView(kind: .image, src: Self.src, name: "a.svg"), in: box) == box)
        #expect(size(NMediaView(kind: .image, name: "a.png", message: "Loading..."), in: box) == box)
        #expect(size(NMediaView(kind: .binary, name: "a.bin", info: "2 KB"), in: box) == box)
    }

    @Test("a card's words stand in the middle while they fit, and wrap from the left edge")
    func cardWords() {
        let look = NMediaCardLook(name: "storefront.sqlite", info: "SQLite database, 2.4 MB")
        let whole = NMediaCardLook.lines(look.name, room: nil).layout.width
        let fits = NMediaCardLook.lines(look.name, room: whole + 40)
        #expect(abs(fits.left - 20) < 0.001)
        let details = look.info.map { NMediaCardLook.lines($0, room: 60) }
        #expect(details?.left == 0)
        #expect((details?.layout.lines.count ?? 0) > 1)
        #expect(NMediaCardLook(name: "a.bin", info: "").info == nil)
    }

    @Test("the bar keeps its least height on one line and grows when it wraps")
    func bar() {
        let bar = { (width: CGFloat) in
            NMediaBar {
                NMediaBarFace()
                Color.clear.frame(width: 100, height: 20)
                Color.clear.frame(width: 60, height: 20).layoutValue(key: NMediaBarEnd.self, value: true)
            }
            .frame(width: width)
        }
        let height = { (width: CGFloat) in
            size(bar(width), in: CGSize(width: width, height: 500)).height
        }
        // Both items, the gap and the padding on each side: 100 + 4 + 60 + 16.
        #expect(height(180) == GMMediaViewTokens.barMinHeight)
        #expect(height(170) == 47)
    }
}
