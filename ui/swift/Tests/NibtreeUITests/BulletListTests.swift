import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

@Suite("BulletList")
@MainActor
struct BulletListTests {
    private let long = "A long fact that wraps onto more than one line beside its bullet"

    @Test("the bullet has WebKit's size and place for a 12 point ascent")
    func marker() {
        let rect = NBulletMarker.rect(ascent: 12, baseline: 15)
        #expect(rect == CGRect(x: GMBulletListTokens.indent - 15, y: 9, width: 4.5, height: 4.5))
    }

    @Test("a long item wraps in the room beside the bullet, and the list grows by its lines")
    func wraps() {
        let look = NBulletListLook(texts: ["Short", long], tone: .text)
        let layouts = look.measure(width: 160)
        #expect(layouts[0].lines.count == 1)
        #expect(layouts[1].lines.count > 1)
        // A wrapped line's trailing space hangs outside, so only the line count is exact.
        #expect(look.height(layouts) == CGFloat(1 + layouts[1].lines.count) * look.line.height)
    }

    @Test("without a width every item is one line")
    func natural() {
        let look = NBulletListLook(texts: ["Short", long], tone: .text)
        #expect(look.measure(width: nil).allSatisfy { $0.lines.count == 1 })
    }

    @Test("a line is the code-small size times the airy line height")
    func lineHeight() {
        #expect(abs(NBulletType.line.height - GMFontSize.codeSmall * GMLineHeight.airy) < 0.02)
    }

    @Test("a list with nothing to show takes no height")
    func empty() {
        let look = NBulletListLook(texts: [], tone: .textDim)
        #expect(look.height(look.measure(width: 200)) == 0)
    }
}
