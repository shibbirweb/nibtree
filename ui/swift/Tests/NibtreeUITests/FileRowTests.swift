import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// FileRow.svelte's flex row: where each part goes.
@Suite("FileRow")
@MainActor
struct FileRowTests {
    private func look(
        badge: String = "", icon: NFileIconView? = nil, nested: Bool = false, variant: NFileRowVariant = .changes,
        checked: Bool? = nil, selected: Bool = false
    ) -> NFileRowLook {
        NFileRowLook(
            kind: .modified, name: "main.rs", directory: "src", note: "", badge: badge, icon: icon,
            selected: selected, nested: nested, variant: variant, checked: checked)
    }

    @Test("a changes row is indented, more when nested; a plain list is not")
    func padding() {
        #expect(look().paddingLeft == GMFileRowTokens.paddingLeft)
        #expect(look(nested: true).paddingLeft == GMFileRowTokens.nestedPaddingLeft)
        #expect(look(variant: .list).paddingLeft == GMFileRowTokens.listPaddingX)
    }

    @Test("the checkbox comes first, then the letter; with no icon the words follow the letter")
    func lead() {
        let row = look(checked: true)
        let parts = row.parts(width: 300, actions: nil)
        #expect(parts.checkbox == GMFileRowTokens.paddingLeft)
        let letter: CGFloat = GMFileRowTokens.paddingLeft + NCheckboxBox.side + GMFileRowTokens.gap
        #expect(parts.letter == letter)
        let text: CGFloat = letter + GMFileRowTokens.letterWidth + GMFileRowTokens.gap
        #expect(parts.text == text)
        #expect(parts.icon == nil)
    }

    @Test("the tag and the buttons sit at the row's end; the words take the rest")
    func tail() {
        let row = look(badge: "LFS")
        let parts = row.parts(width: 300, actions: 41)
        let end: CGFloat = 300 - GMFileRowTokens.paddingRight - 41
        #expect(parts.actions == end)
        #expect((parts.tag ?? 0) + (row.tagWidth ?? 0) + GMFileRowTokens.gap == end)
    }

    @Test("a folder keeps the margin and the space the template leaves before it")
    func directoryRoom() {
        #expect(look().directoryMargin > GMSpace.s3)
        #expect(look(variant: .list).directoryMargin - look().directoryMargin == GMSpace.s4 - GMSpace.s3)
    }

    @Test("the buttons show under the pointer, on the selected row and while one of them has the keyboard")
    func actions() {
        #expect(!look().showsActions(hovering: false, focused: false))
        #expect(look().showsActions(hovering: true, focused: false))
        #expect(look().showsActions(hovering: false, focused: true))
        #expect(look(selected: true).showsActions(hovering: false, focused: false))
    }

    @Test("a selected row has room for its buttons, one without buttons has no gap for them")
    func selectedRow() {
        let width = { (selected: Bool, titles: [String]) -> CGFloat in
            let row = NFileRow(
                kind: .modified, name: "main.rs", selected: selected,
                actions: titles.map { NFileRowAction(icon: .plus, title: $0) {} })
            return NSHostingController(rootView: row.fixedSize()).sizeThatFits(in: CGSize(width: 900, height: 90)).width
        }
        let plain = width(true, [])
        let buttons: CGFloat = 2 * GMFileRowTokens.actionSize + NFileRowLook.actionsGap + GMFileRowTokens.gap
        let room: CGFloat = width(true, ["Stage", "Discard"]) - plain
        #expect(width(false, ["Stage", "Discard"]) == plain)
        #expect(abs(room - buttons) < 0.01)
    }

    @Test("a button that is off keeps its place and does nothing; the others run")
    func disabledAction() {
        let action = NFileRowAction(icon: .merge, title: "Resolve in merge tool", disabled: true) {}
        #expect(action.disabled)
        #expect(!NFileRowAction(icon: .plus, title: "Stage") {}.disabled)
        let width = { (action: NFileRowAction) -> CGFloat in
            let row = NFileRow(kind: nil, name: "a.ts", selected: true, actions: [action])
            return NSHostingController(rootView: row.fixedSize()).sizeThatFits(in: CGSize(width: 900, height: 90)).width
        }
        #expect(width(action) == width(NFileRowAction(icon: .plus, title: "Stage") {}))
    }
}
