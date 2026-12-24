import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// PeekPanel.svelte's header row, heights and tones.
@Suite("Peek panel")
struct PeekPanelTests {
    private typealias Span = NPeekPanelLogic.Span

    @Test("the detail follows the title and the actions sit at the end")
    func roomy() {
        let row = NPeekPanelLogic.row(title: 40, detail: 100, actions: [28, 28], width: 400)
        #expect(row.detail == Span(start: 60, length: 100))
        #expect(row.actions == [Span(start: 324, length: 28), Span(start: 360, length: 28)])
    }

    @Test("without a detail or actions only the title is placed")
    func bare() {
        let row = NPeekPanelLogic.row(title: 40, detail: nil, actions: [], width: 400)
        #expect(row == NPeekPanelLogic.Row(detail: nil, actions: []))
        let action = NPeekPanelLogic.row(title: 40, detail: nil, actions: [28], width: 400)
        #expect(action.actions == [Span(start: 360, length: 28)])
    }

    @Test("a header with nothing cut is exactly its natural width")
    func natural() {
        let width = NPeekPanelLogic.natural(title: 40, detail: 100, actions: [28, 28])
        #expect(width == 252)
        let row = NPeekPanelLogic.row(title: 40, detail: 100, actions: [28, 28], width: width)
        #expect(row.detail?.length == 100)
        #expect(row.actions.last == Span(start: width - 12 - 28, length: 28))
        #expect(NPeekPanelLogic.natural(title: 40, detail: nil, actions: []) == 72)
    }

    @Test("a narrow header cuts the detail, never the title, and keeps the actions inside")
    func narrow() {
        let row = NPeekPanelLogic.row(title: 40, detail: 300, actions: [28], width: 240)
        // 240 less the padding (24), three gaps (24) and the title (40) leaves 152 for the detail and the button.
        let detail = row.detail?.length ?? 0
        let action = row.actions[0]
        #expect(abs(detail + action.length - 152) < 0.001)
        #expect(action.length >= GMIconButtonTokens.sizeCompact && action.length < 28)
        #expect(abs(action.start + action.length - 228) < 0.001)
    }

    @Test("a title wider than the panel leaves the detail nothing and pushes the actions out")
    func longTitle() {
        let row = NPeekPanelLogic.row(title: 300, detail: 100, actions: [28], width: 200)
        #expect(row.detail == Span(start: 320, length: 0))
        #expect(row.actions == [Span(start: 336, length: GMIconButtonTokens.sizeCompact)])
    }

    @Test("the heights are the view height tokens")
    func heights() {
        #expect(NPeekPanelHeight.allCases.map(\.points) == [120, 160, 240, 360, 468])
    }

    @Test("the lines take the change's colors")
    func tones() {
        #expect(
            NPeekPanelTone.allCases.map(\.token) == [.diffAddedEdge, .diffModifiedEdge, .danger, .borderStrong])
    }

    @MainActor
    @Test("the content gets what the header and the lines leave; an empty detail is none")
    func look() {
        let look = NPeekPanelLook(title: "cart.ts", detail: "", tone: .added, height: .medium)
        #expect(look.detail == nil)
        #expect(look.spoken == "cart.ts")
        #expect(look.bodyTop == 33)
        #expect(look.bodyHeight == 206)
        #expect(look.middle == 16.5)
        let counted = NPeekPanelLook(title: "cart.ts", detail: "2 of 4", tone: .added, height: .medium)
        #expect(counted.spoken == "cart.ts, 2 of 4")
    }
}
