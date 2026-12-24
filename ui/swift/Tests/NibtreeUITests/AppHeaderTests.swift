import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// AppHeader.svelte's box, its two sides, its glow, and how a row gives way.
@Suite("AppHeader")
@MainActor
struct AppHeaderTests {
    private typealias Tokens = GMAppHeaderTokens

    private func look(_ style: NAppHeaderStyle = .flat, controls: Bool = false) -> NAppHeaderLook {
        NAppHeaderLook(style: style, tint: .none, windowControls: controls)
    }

    private func size(_ header: some View, width: CGFloat = 400) -> CGSize {
        NSHostingController(rootView: header).sizeThatFits(in: CGSize(width: width, height: 500))
    }

    @Test("alone, the line is inside the bar's height; under a menu row it is added to it")
    func heights() {
        #expect(look().height(menu: nil) == Tokens.height)
        #expect(look(.rounded).height(menu: nil) == Tokens.height)
        #expect(look().height(menu: 28) == 28 + Tokens.height + NAppHeaderLook.line)
        #expect(look(.rounded).height(menu: 28) == 28 + Tokens.height)
    }

    @Test("the content is centered above the line, or in the bar's own row under a menu row")
    func middles() {
        #expect(look().middle(menu: nil) == (Tokens.height - NAppHeaderLook.line) / 2)
        #expect(look(.rounded).middle(menu: nil) == Tokens.height / 2)
        #expect(look().middle(menu: 28) == 28 + Tokens.height / 2)
    }

    @Test("the window's own buttons get room at the left, which the menu row keeps too")
    func controls() {
        #expect(look().leading == Tokens.paddingX)
        #expect(look().menuLeft == 0)
        #expect(look(controls: true).leading == Tokens.controlsInset)
        #expect(look(controls: true).menuLeft == Tokens.controlsInset - Tokens.paddingX)
    }

    @Test("the end side takes what it needs, the start side what is left, down to nothing")
    func sides() {
        let room = 400 - 2 * Tokens.paddingX - Tokens.gap
        #expect(look().sides(width: 400, end: 100) == NAppHeaderLook.Sides(start: room - 100, end: 100))
        #expect(look().sides(width: 400, end: 0) == NAppHeaderLook.Sides(start: room, end: 0))
        #expect(look().sides(width: 400, end: 900) == NAppHeaderLook.Sides(start: 0, end: room))
        #expect(look().sides(width: 10, end: 50) == NAppHeaderLook.Sides(start: 0, end: 0))
    }

    @Test("every tint but none has a color, and the glow fades to nothing, stronger in the dark")
    func tints() {
        #expect(NProjectTint.none.token == nil)
        for tint in NProjectTint.allCases where tint != .none {
            #expect(tint.token != nil)
        }
        for dark in [false, true] {
            let shares = NProjectGlow.shares(dark: dark)
            #expect(shares.count == NProjectGlow.stops.count)
            #expect(shares == shares.sorted(by: >))
            #expect(shares.last == 0)
        }
        #expect(NProjectGlow.shares(dark: true)[0] > NProjectGlow.shares(dark: false)[0])
    }

    @Test("a row short of room takes it from what can shrink, in proportion to the content past the padding")
    func shrinking() {
        // A fixed 50, and two buttons with 16 points of padding around 100 and 50 points of content.
        let widths = NShrinkRow.widths(natural: [50, 116, 66], least: [50, 16, 16], room: 202)
        #expect(widths[0] == 50)
        #expect(abs(widths[1] - 96) < 0.001)
        #expect(abs(widths[2] - 56) < 0.001)
        #expect(NShrinkRow.widths(natural: [50, 116], least: [50, 16], room: 10) == [50, 16])
        #expect(NShrinkRow.widths(natural: [50, 116], least: [50, 16], room: 300) == [50, 116])
        #expect(NShrinkRow.widths(natural: [], least: [], room: 300).isEmpty)
    }

    @Test("the header fills the width on offer at its own height, also when its content does not fit")
    func fills() {
        let long = String(repeating: "a-long-repository-name-", count: 10)
        let bar = CGSize(width: 400, height: Tokens.height)
        #expect(size(NAppHeader { EmptyView() }) == bar)
        #expect(size(NAppHeader(busy: long) { NText(long, truncate: true) }) == bar)
        let menu = NAppHeader(
            menuBar: { NMenuBar(menus: [NMenuBarMenu(label: "File", items: [])], surface: .none) },
            start: { NText("nibtree") })
        #expect(size(menu).height == GMMenuBarTokens.height + Tokens.height + NAppHeaderLook.line)
    }

    @Test("a ghost button with a truncated label takes less room than its words; a plain one keeps its padding")
    func ghostLabel() {
        let picker = NButton(variant: .ghost, icon: .folder, trailingIcon: .chevronDown) {
        } label: {
            NText("storefront-customer-portal", truncate: true)
        }
        #expect(size(picker.fixedSize()).width > 120)
        #expect(size(picker, width: 120).width == 120)
        #expect(size(picker, width: 1).width == 2 * GMButtonTokens.ghostPaddingX)
    }
}
