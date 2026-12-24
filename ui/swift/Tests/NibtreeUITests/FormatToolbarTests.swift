import AppKit
import CoreGraphics
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// FormatToolbar.svelte's lines of tools, where a click lands, and which tools the keyboard reaches.
@Suite("FormatToolbar")
@MainActor
struct FormatToolbarTests {
    private let toolWidth = GMFormatToolbarTokens.toolMinWidth
    private let left = GMFormatToolbarTokens.paddingLeft
    private let padding = GMFormatToolbarTokens.paddingLeft + GMFormatToolbarTokens.paddingRight

    private func tool(_ id: String, disabled: Bool = false, menu: Bool = false) -> NFormatTool {
        NFormatTool(id: id, icon: .bold, label: id, disabled: disabled, menu: menu)
    }

    /// A look whose items are placed as its frame would at `width`.
    private func look(_ items: [NFormatTool?], width: CGFloat = 400) -> NFormatToolbarLook {
        let look = NFormatToolbarLook(items: items)
        look.placed.plan = NFormatToolbarPlan(items: items, width: width)
        return look
    }

    @Test("tools sit side by side at the least height, centered above the line")
    func oneLine() {
        let plan = NFormatToolbarPlan(items: [tool("a"), tool("b")], width: 400)
        #expect(plan.size == CGSize(width: 400, height: GMFormatToolbarTokens.minHeight))
        #expect(plan.frames[0].minX == left)
        #expect(plan.frames[0].size == CGSize(width: toolWidth, height: GMFormatToolbarTokens.toolHeight))
        #expect(plan.frames[1].minX == plan.frames[0].maxX + NFormatToolbarPlan.gap)
        #expect(plan.frames[0].midY == (GMFormatToolbarTokens.minHeight - NFormatToolbarPlan.line) / 2)
    }

    @Test("a menu tool has room for its chevron")
    func menuTool() {
        let plan = NFormatToolbarPlan(items: [tool("a", menu: true)], width: 400)
        let icons = NIconSize.normal.points + NFormatToolbarPlan.gap + NIconSize.xsmall.points
        #expect(plan.frames[0].width == icons + 2 * GMFormatToolbarTokens.toolPaddingX)
    }

    @Test("a divider is a thin line with space around it, level with the tools")
    func divider() {
        let frames = NFormatToolbarPlan(items: [tool("a"), nil, tool("b")], width: 400).frames
        #expect(frames[1].size == CGSize(width: 1, height: GMFormatToolbarTokens.dividerHeight))
        #expect(frames[1].minX == frames[0].maxX + NFormatToolbarPlan.gap + GMSpace.s2)
        #expect(frames[2].minX == frames[1].maxX + GMSpace.s2 + NFormatToolbarPlan.gap)
        #expect(frames[1].midY == frames[0].midY)
    }

    @Test("a tool that does not fit starts a new line; one that just fits stays")
    func wraps() {
        let items = [tool("a"), tool("b"), tool("c")]
        let two = padding + 2 * toolWidth + NFormatToolbarPlan.gap
        let plan = NFormatToolbarPlan(items: items, width: two)
        #expect(plan.frames[1].minY == plan.frames[0].minY)
        #expect(plan.frames[2].minX == left)
        #expect(plan.frames[2].minY == plan.frames[0].maxY + NFormatToolbarPlan.gap)
        #expect(plan.frames[0].minY == GMFormatToolbarTokens.paddingY)
        #expect(
            plan.size.height
                == plan.frames[2].maxY + GMFormatToolbarTokens.paddingY + NFormatToolbarPlan.line)
        #expect(NFormatToolbarPlan(items: items, width: two - 1).frames[1].minX == left)
    }

    @Test("without a width it is as wide as its tools, and with no tools or no room it still has a size")
    func sizes() {
        let least = GMFormatToolbarTokens.minHeight
        let free = NFormatToolbarPlan(items: [tool("a"), tool("b")], width: nil)
        #expect(free.size == CGSize(width: padding + 2 * toolWidth + NFormatToolbarPlan.gap, height: least))
        #expect(NFormatToolbarPlan(items: [], width: nil).size == CGSize(width: padding, height: least))
        #expect(NFormatToolbarPlan(items: [], width: 200).size == CGSize(width: 200, height: least))
        #expect(NFormatToolbarPlan(items: [tool("a", menu: true)], width: 0).frames[0].width == toolWidth)
    }

    @Test("a click finds the tool under it, not a divider or the space beside it")
    func hit() {
        let look = look([tool("a"), nil, tool("b", disabled: true)])
        let frames = look.placed.plan.frames
        #expect(look.index(at: CGPoint(x: frames[0].midX, y: frames[0].midY)) == 0)
        #expect(look.index(at: CGPoint(x: frames[1].midX, y: frames[1].midY)) == nil)
        #expect(look.index(at: CGPoint(x: frames[2].midX, y: frames[2].midY)) == 2)
        #expect(look.index(at: CGPoint(x: frames[2].maxX + 5, y: frames[2].midY)) == nil)
    }

    @Test("the keyboard passes over dividers and tools that are off")
    func keyboard() {
        let look = look([tool("a", disabled: true), nil, tool("b"), nil, tool("c")])
        #expect(look.focus(0) == 2)
        #expect(look.focus(4) == 4)
        #expect(look.focus(9) == 2)
        #expect(NRoving.next(2, count: 5, key: .next, disabled: look.skips) == 4)
        #expect(NRoving.next(2, count: 5, key: .previous, disabled: look.skips) == 4)
        #expect(self.look([nil, tool("a", disabled: true)]).focus(0) == nil)
    }

    @Test("the view fills the width on offer and grows with its lines")
    func view() {
        let items = (1...8).map { tool("\($0)") }
        let host = NSHostingController(rootView: NFormatToolbar(items: items, label: "Format") { _, _ in })
        let wide = host.sizeThatFits(in: CGSize(width: 400, height: 300))
        #expect(wide == CGSize(width: 400, height: GMFormatToolbarTokens.minHeight))
        let narrow = host.sizeThatFits(in: CGSize(width: 120, height: 300))
        #expect(narrow == NFormatToolbarPlan(items: items, width: 120).size)
    }
}
