import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// MenuBar.svelte's row of names, its keys, and where a click lands.
@Suite("MenuBar")
@MainActor
struct MenuBarTests {
    private func menus(_ labels: [String]) -> [NMenuBarMenu] {
        labels.map { NMenuBarMenu(label: $0, items: []) }
    }

    private func look(_ labels: [String] = ["File", "Edit"], surface: NMenuBarSurface = .panel) -> NMenuBarLook {
        NMenuBarLook(menus: menus(labels), surface: surface)
    }

    @Test("Left, Right, Home and End move along the bar; the other keys open")
    func keys() {
        #expect(NMenuBarLook.move(for: .leftArrow) == .previous)
        #expect(NMenuBarLook.move(for: .rightArrow) == .next)
        #expect(NMenuBarLook.move(for: .home) == .first)
        #expect(NMenuBarLook.move(for: .end) == .last)
        for key in [KeyEquivalent.downArrow, .return, .space] {
            #expect(NMenuBarLook.move(for: key) == nil)
        }
    }

    @Test("stepping wraps at both ends, and an empty bar has nowhere to go")
    func steps() {
        #expect(NRoving.next(0, count: 3, key: .next) == 1)
        #expect(NRoving.next(2, count: 3, key: .next) == 0)
        #expect(NRoving.next(0, count: 3, key: .previous) == 2)
        #expect(NRoving.next(0, count: 0, key: .next) == -1)
    }

    @Test("the names sit side by side, centered in the room above the panel's line")
    func frames() {
        let frames = look().frames
        #expect(frames.count == 2)
        #expect(frames[0].minX == GMMenuBarTokens.paddingX)
        #expect(frames[1].minX == frames[0].maxX + GMMenuBarTokens.gap)
        #expect(frames[0].height == GMMenuBarTokens.itemHeight)
        let free = GMMenuBarTokens.height - GMMenuBarTokens.itemHeight
        #expect(frames[0].minY == (free - NMenuBarLook.line) / 2)
        #expect(look(surface: .none).frames[0].minY == free / 2)
    }

    @Test("a strong name is wider, set in bold")
    func strong() {
        let bold = NMenuBarLook(menus: [NMenuBarMenu(label: "Nibtree", items: [], strong: true)], surface: .panel)
        #expect(bold.frames[0].width > look(["Nibtree"]).frames[0].width)
    }

    @Test("a click finds the name under it; the bar's edge and its end belong to none")
    func hit() {
        let look = look()
        let middle = GMMenuBarTokens.height / 2
        #expect(look.index(at: CGPoint(x: 1, y: middle)) == nil)
        #expect(look.index(at: CGPoint(x: look.frames[0].midX, y: middle)) == 0)
        #expect(look.index(at: CGPoint(x: look.frames[1].midX, y: middle)) == 1)
        #expect(look.index(at: CGPoint(x: look.naturalWidth + 5, y: middle)) == nil)
        #expect(look.index(at: CGPoint(x: look.frames[0].midX, y: 0)) == nil)
    }

    @Test("the bar fills the width on offer at the token's height, also without menus or room")
    func sizes() {
        for labels in [["File", "Edit"], [], ["A menu with a name far too long for its bar"]] {
            let host = NSHostingController(rootView: NMenuBar(menus: menus(labels)))
            let size = host.sizeThatFits(in: CGSize(width: 200, height: 100))
            #expect(size == CGSize(width: 200, height: GMMenuBarTokens.height))
        }
        #expect(look([]).naturalWidth == 2 * GMMenuBarTokens.paddingX)
    }
}
