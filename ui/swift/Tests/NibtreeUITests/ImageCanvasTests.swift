import AppKit
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers

@testable import NibtreeUI

/// NImageCanvas: what it reads, how large it draws it and where, and its scroll view.
@Suite("ImageCanvas")
@MainActor
struct ImageCanvasTests {
    private static let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="120" height="80"><rect width="120" height="80"/></svg>
        """

    /// A plain picture's file, with its camera's orientation when given.
    private func file(_ type: UTType, width: Int, height: Int, orientation: Int = 1) throws -> Data {
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let cg = try #require(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        let picture = try #require(cg.makeImage())
        let data = NSMutableData()
        let target = try #require(
            CGImageDestinationCreateWithData(data as CFMutableData, type.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(
            target, picture, [kCGImagePropertyOrientation: orientation] as [CFString: Any] as CFDictionary)
        #expect(CGImageDestinationFinalize(target))
        return data as Data
    }

    private func url(_ data: Data) -> String {
        "data:image/png;base64," + data.base64EncodedString()
    }

    private func look(_ width: Int, _ height: Int, scale: Double? = nil) throws -> NImageCanvasLook {
        NImageCanvasLook(image: NCanvasImage(try file(.png, width: width, height: height)), scale: scale)
    }

    @Test("reads data and file URLs, and nothing else")
    func reads() throws {
        let png = try file(.png, width: 6, height: 4)
        #expect(NCanvasImage.data(url(png)) == png)
        #expect(NCanvasImage.data("data:text/plain,a%20b") == Data("a b".utf8))
        let spot = FileManager.default.temporaryDirectory.appendingPathComponent("canvas \(UUID().uuidString).png")
        try png.write(to: spot)
        defer { try? FileManager.default.removeItem(at: spot) }
        #expect(NCanvasImage.data(spot.absoluteString) == png)
        #expect(NCanvasImage.data(spot.absoluteString + "?version=2") == png)
        #expect(NCanvasImage.data("https://example.com/a.png") == nil)
        #expect(NCanvasImage.data("file:///missing/a.png") == nil)
        #expect(NCanvasImage.data("") == nil)
    }

    @Test("the real size is the pixels, upright, or a drawing's own size; nil when unreadable")
    func natural() throws {
        #expect(NCanvasImage(try file(.png, width: 6, height: 4)).natural == CGSize(width: 6, height: 4))
        let turned = try file(.jpeg, width: 60, height: 40, orientation: 6)
        #expect(NCanvasImage(turned).natural == CGSize(width: 40, height: 60))
        #expect(NCanvasImage(Data(Self.svg.utf8)).natural == CGSize(width: 120, height: 80))
        #expect(NCanvasImage(Data("words".utf8)).natural == nil)
        #expect(NCanvasImage(nil).natural == nil)
    }

    @Test("canvases of one URL share the image, which goes with the last of them")
    func shares() throws {
        let src = url(try file(.png, width: 7, height: 5))
        weak var kept: NCanvasImage?
        do {
            let image = NCanvasImage.load(src)
            #expect(NCanvasImage.load(src) === image)
            kept = image
        }
        #expect(kept == nil)
    }

    @Test("the width is whole points and at least one, and the height follows it")
    func drawn() {
        let natural = CGSize(width: 97, height: 64)
        #expect(NImageCanvasLook.drawn(natural, scale: nil) == natural)
        #expect(NImageCanvasLook.drawn(natural, scale: 1) == natural)
        let half = NImageCanvasLook.drawn(natural, scale: 0.5)
        #expect(half.width == 49)
        #expect(abs(half.height - 49 * 64 / 97) < 0.001)
        #expect(NImageCanvasLook.drawn(natural, scale: 0.0001).width == 1)
    }

    @Test("a smaller image stands in the middle, a larger one starts at the padding")
    func places() throws {
        let look = try look(96, 64)
        let middle = look.imageRect(in: CGSize(width: 320, height: 200), scale: 2)
        #expect(middle == CGRect(x: 112, y: 68, width: 96, height: 64))
        let tight = look.imageRect(in: CGSize(width: 100, height: 60), scale: 2)
        #expect(tight == CGRect(x: 16, y: 16, width: 96, height: 64))
    }

    @Test("it overflows once the image and its padding are larger than the box")
    func overflows() throws {
        let look = try look(96, 64)
        #expect(look.content == CGSize(width: 128, height: 96))
        #expect(!look.overflows(CGSize(width: 128, height: 96)))
        #expect(look.overflows(CGSize(width: 127, height: 96)))
        #expect(look.overflows(CGSize(width: 128, height: 95)))
    }

    @Test("the checkerboard colors two quarters of each tile, up to the edges")
    func squares() {
        let squares = NImageCanvasLook.squares(in: CGSize(width: 20, height: 16))
        #expect(squares.count == 4)
        #expect(squares[0] == CGRect(x: 8, y: 0, width: 8, height: 8))
        #expect(squares[1] == CGRect(x: 0, y: 8, width: 8, height: 8))
        #expect(NImageCanvasLook.squares(in: .zero).isEmpty)
    }

    @Test("the canvas fills its room, or is as big as the image and its padding")
    func fills() throws {
        let canvas = NImageCanvas(src: url(try file(.png, width: 96, height: 64)), alt: "A picture")
        let size = { (view: AnyView) in
            NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: 300, height: 200))
        }
        #expect(size(AnyView(canvas)) == CGSize(width: 300, height: 200))
        #expect(size(AnyView(canvas.fixedSize())) == CGSize(width: 128, height: 96))
    }

    @Test("the scroll view's page keeps a small image in the middle and stops at its ends")
    func scrolls() throws {
        let view = NImageCanvasScroll(frame: CGRect(x: 0, y: 0, width: 200, height: 100))
        view.scrollerStyle = .overlay
        view.show(try look(96, 64), palette: .light)
        #expect(view.documentView?.frame.size == CGSize(width: 200, height: 100))
        view.show(try look(96, 64, scale: 4), palette: .light)
        #expect(view.documentView?.frame.size == CGSize(width: 416, height: 288))
        view.scroll(to: CGPoint(x: 50, y: 40))
        #expect(view.contentView.bounds.origin == CGPoint(x: 50, y: 40))
        view.scroll(to: CGPoint(x: 5000, y: 5000))
        #expect(view.contentView.bounds.origin == CGPoint(x: 216, y: 188))
        view.show(try look(96, 64), palette: .light)
        #expect(view.contentView.bounds.origin == .zero)
    }

    @Test("a pinch asks for a step each quarter, and starts over after it")
    func pinches() {
        var pinch = NPinchSteps()
        let changes: [CGFloat] = [0.125, 0.125, -0.125, -0.25]
        let steps = changes.map { pinch.add($0) }
        #expect(steps == [nil, true, nil, false])
    }
}
