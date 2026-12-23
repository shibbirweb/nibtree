import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// PaletteRow.svelte's flex row: the title and the folder (`flex: 1`) share the free room, the reason, container and
/// detail (`flex: 0 1 auto`) give it up when there is none, everything else keeps its width.
@Suite("PaletteRow")
@MainActor
struct PaletteRowTests {
    private let gap = GMSpace.s4
    private let padding = GMCommandPaletteTokens.rowPaddingX

    @Test("the title and the folder share the free room equally")
    func shares() {
        let look = NPaletteRowLook(
            item: NPaletteItem(id: "a", title: "cart.ts", icon: .file, folder: "src/lib"), selected: false)
        let slots = look.slots(width: 400, end: nil)
        let free = 400 - 2 * padding - NIconSize.normal.points - 2 * gap
        #expect(abs(slots[.title]!.width - free / 2) < 0.01)
        #expect(abs(slots[.folder]!.width - free / 2) < 0.01)
        #expect(slots[.lead]!.x == padding)
        #expect(slots[.title]!.x == padding + NIconSize.normal.points + gap)
    }

    @Test("missing room comes from the detail, the title keeps none")
    func shrinks() {
        let look = NPaletteRowLook(
            item: NPaletteItem(id: "a", title: "Settings", detail: "a long detail that has to shrink", keys: "⌘,"),
            selected: false)
        let detail = look.detail!.layout(width: nil).width
        let keys = look.kbdWidth(look.keys!)
        let width = 2 * padding + 2 * gap + keys + detail - 40
        let slots = look.slots(width: width, end: nil)
        #expect(slots[.title]!.width == 0)
        #expect(abs(slots[.detail]!.width - (detail - 40)) < 0.01)
        #expect(abs(slots[.keys]!.width - keys) < 0.01)
    }

    @Test("the reason shows only on a disabled row")
    func reason() {
        let off = NPaletteRowLook(
            item: NPaletteItem(id: "a", title: "Push", disabled: true, reason: "No repository"), selected: false)
        let on = NPaletteRowLook(item: NPaletteItem(id: "a", title: "Push", reason: "No repository"), selected: false)
        #expect(off.slots(width: 300, end: nil)[.reason] != nil)
        #expect(on.slots(width: 300, end: nil)[.reason] == nil)
        #expect(off.titleTone == .textFaint)
    }

    @Test("an empty prefix shows three dots in a key at least the minimum width")
    func prefix() {
        let look = NPaletteRowLook(item: NPaletteItem(id: "a", title: "Go to file", prefix: ""), selected: false)
        guard case .prefix(let spec) = look.lead else {
            Issue.record("no prefix")
            return
        }
        #expect(spec.text == "...")
        #expect(look.slots(width: 300, end: nil)[.lead]!.width >= GMCommandPaletteTokens.prefixMinWidth)
    }

    @Test("an outline's indent is a part of its own, with a gap after it")
    func indent() {
        let badge = NPaletteItem.Badge(letter: "F", tone: .function)
        let item = NPaletteItem(id: "a", title: "total", badge: badge, depth: 2)
        let slots = NPaletteRowLook(item: item, selected: false).slots(width: 300, end: nil)
        #expect(slots[.indent]!.width == 2 * GMCommandPaletteTokens.indent)
        #expect(slots[.lead]!.x == padding + 2 * GMCommandPaletteTokens.indent + gap)
    }

    @Test("a file's git state colors the title, even when disabled")
    func tone() {
        let look = NPaletteRowLook(
            item: NPaletteItem(id: "a", title: "tax.ts", disabled: true, tone: .modified), selected: false)
        #expect(look.titleTone == .accent)
        let deleted = NPaletteRowLook(item: NPaletteItem(id: "a", title: "old.ts", tone: .deleted), selected: false)
        #expect(deleted.titleTone == .danger)
    }

    @Test("end buttons take a slot at the row's end")
    func end() {
        let look = NPaletteRowLook(item: NPaletteItem(id: "a", title: "cart.ts", keys: "⌘P"), selected: false)
        let slots = look.slots(width: 300, end: 20)
        #expect(abs(slots[.end]!.x - (300 - padding - 20)) < 0.01)
    }

    @Test("the tooltip is the reason when disabled")
    func help() {
        #expect(NPaletteItem(id: "a", title: "Push", tooltip: "tip", disabled: true, reason: "why").help == "why")
        #expect(NPaletteItem(id: "a", title: "Push", tooltip: "tip").help == "tip")
    }
}
