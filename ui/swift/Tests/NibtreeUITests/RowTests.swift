import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// Row.svelte's size rules.
@Suite("Row")
struct RowTests {
    private func look(_ size: NRowSize, depth: Int = 0, line: Bool = false) -> NRowLook {
        NRowLook(
            size: size, selected: false, disabled: false, depth: depth, expanded: nil, align: .center,
            alwaysShown: false, line: line, mark: false, interactive: false, acts: false)
    }

    @Test("fixed rows keep their token height whatever their content")
    func fixed() {
        #expect(look(.list).height(content: 40) == GMRowTokens.listHeight)
        #expect(look(.history).height(content: 0) == GMRowTokens.historyHeight)
    }

    @Test("entry rows are their content and padding; large and section rows keep a minimum")
    func growing() {
        #expect(look(.entry).height(content: 16) == 16 + 2 * GMRowTokens.entryPaddingY)
        #expect(look(.large).height(content: 16) == GMRowTokens.largeMinHeight)
        #expect(look(.section).height(content: 40) == 40)
    }

    @Test("an indent adds a step per depth to the start padding, and a line adds its point under an entry")
    func indentAndLine() {
        #expect(look(.tree, depth: 2).padding.left == GMRowTokens.treePaddingX + 2 * GMRowTokens.indent)
        #expect(look(.entry, line: true).height(content: 16) == 16 + 2 * GMRowTokens.entryPaddingY + 1)
    }

    @Test("a list box's last row has its line's point under its own height")
    func lineOutside() {
        #expect(look(.list, line: true).height(content: 16, lineOutside: true) == GMRowTokens.listHeight + 1)
        #expect(look(.entry, line: true).height(content: 16, lineOutside: true) == 17 + 2 * GMRowTokens.entryPaddingY)
        #expect(look(.section, line: true).height(content: 0, lineOutside: true) == GMRowTokens.sectionHeight + 1)
        #expect(look(.list).height(content: 16, lineOutside: true) == GMRowTokens.listHeight)
    }

    private func widths(_ natural: [CGFloat], grows: [Bool], shortens: [Bool], room: CGFloat) -> [CGFloat] {
        NRowLayout.widths(natural: natural, grows: grows, shortens: shortens, room: room)
    }

    @Test("a long name gives way to the rest of the row, two of them in proportion to their widths")
    func shortens() {
        #expect(widths([200, 20, 0], grows: [false, false, true], shortens: [true, false, false], room: 120)
            == [100, 20, 0])
        #expect(widths([200, 100], grows: [false, false], shortens: [true, true], room: 150) == [100, 50])
        #expect(widths([200, 20], grows: [false, false], shortens: [true, false], room: 10) == [0, 20])
    }

    @Test("a text that gives way shortens before its neighbours, down to a fifth of the row")
    func givesWay() {
        func widths(_ natural: [CGFloat], room: CGFloat) -> [CGFloat] {
            NRowLayout.widths(
                natural: natural, grows: [false, false], shortens: [true, true], first: [false, true], room: room
            ).map { $0.rounded() }
        }
        #expect(widths([40, 800], room: 640) == [40, 600])
        #expect(widths([800, 200], room: 500) == [400, 100])
        #expect(widths([800, 50], room: 500) == [450, 50])
        #expect(widths([100, 100], room: 300) == [100, 100])
    }

    @Test("with room for everything only growing content gets wider, and whole words never get narrower")
    func keepsWidths() {
        #expect(widths([50, 20, 0], grows: [false, false, true], shortens: [true, false, false], room: 100)
            == [50, 20, 30])
        #expect(widths([50, 20], grows: [false, false], shortens: [true, false], room: 100) == [50, 20])
        #expect(widths([200, 20], grows: [false, false], shortens: [false, false], room: 100) == [200, 20])
        #expect(widths([], grows: [], shortens: [], room: 100).isEmpty)
    }
}
