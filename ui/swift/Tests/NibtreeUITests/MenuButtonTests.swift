import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// MenuButton.svelte's choice of button, and where its menu opens.
@Suite("MenuButton")
@MainActor
struct MenuButtonTests {
    /// As big as the view wants to be.
    private func natural<Content: View>(_ view: Content) -> CGSize {
        NSHostingController(rootView: view.fixedSize()).sizeThatFits(in: CGSize(width: 1000, height: 1000))
    }

    @Test("the menu opens two points under the button, from its left edge or its right edge")
    func place() {
        let trigger = CGRect(x: 40, y: 10, width: 26, height: 24)
        #expect(NMenuPlace.point(below: trigger, alignEnd: false) == CGPoint(x: 40, y: 36))
        #expect(NMenuPlace.point(below: trigger, alignEnd: true) == CGPoint(x: 66, y: 36))
    }

    @Test("without words it is as big as an icon button, with words as a button")
    func sizes() {
        let dots = natural(NMenuButton(items: [], label: "More"))
        #expect(dots == natural(NIconButton(icon: .more, label: "More") {}))
        #expect(dots.height == GMIconButtonTokens.size)
        let words = natural(NMenuButton(items: [], label: "Branch", icon: .branch, text: "main"))
        #expect(words == natural(NButton("main", icon: .branch) {}))
        #expect(words.height == GMButtonTokens.height)
    }

    @Test("a header's picker is a ghost button with a chevron, its views and its count")
    func picker() {
        let picker = natural(
            NMenuButton(items: [], label: "Repository", icon: .folderGit, count: 3) { NText("web", truncate: true) })
        let button = natural(
            NButton(variant: .ghost, icon: .folderGit, trailingIcon: .chevronDown, count: 3) {
            } label: {
                NText("web", truncate: true)
            })
        #expect(picker == button)
        let named = natural(
            NMenuButton(items: [], label: "Repository", icon: .folderGit) { NText("a longer name", truncate: true) })
        #expect(named.width > picker.width)
    }

    @Test("a column stretches the button with words")
    func stretched() {
        let button = NMenuButton(items: [], label: "Branch", text: "main")
        let wide = NSHostingController(rootView: button).sizeThatFits(in: CGSize(width: 400, height: 100))
        #expect(wide == CGSize(width: 400, height: GMButtonTokens.height))
    }
}
