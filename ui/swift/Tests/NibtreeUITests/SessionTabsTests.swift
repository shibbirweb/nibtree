import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// SessionTabs.svelte's row of sessions: their boxes, long names, and what a click lands on.
@Suite("SessionTabs")
struct SessionTabsTests {
    private typealias Tokens = GMSessionTabsTokens

    @Test("the sessions stand side by side above the strip's line, their content above their own")
    func boxes() throws {
        let plan = NSessionTabsPlan(names: [60, 40], closable: true)
        let (first, second) = (plan.tabs[0], plan.tabs[1])
        #expect(first.box.minX == Tokens.paddingX)
        #expect(first.box.height == Tokens.height - 1)
        #expect(second.box.minX == first.box.maxX + Tokens.gap)
        #expect(plan.width == second.box.maxX + Tokens.paddingX)
        #expect(first.icon.minX == first.box.minX + Tokens.tabPaddingLeft)
        #expect(first.icon.midY == (first.box.height - Tokens.indicator) / 2)
        #expect(first.nameLeft == first.icon.maxX + Tokens.tabGap)
        #expect(first.nameWidth == 60)
        let close = try #require(first.close)
        #expect(close.minX == first.nameLeft + 60 + Tokens.tabGap)
        #expect(close.width == Tokens.closeSize)
        #expect(first.box.maxX == close.maxX + Tokens.tabPaddingRight)
    }

    @Test("without a close button a session ends after its name")
    func plain() {
        let tab = NSessionTabsPlan(names: [60], closable: false).tabs[0]
        #expect(tab.close == nil)
        #expect(tab.box.maxX == tab.nameLeft + 60 + Tokens.tabPaddingRight)
    }

    @Test("a long name is cut at the widest session, and the close button gives way down to its icon")
    func longNames() throws {
        let tab = NSessionTabsPlan(names: [900], closable: true).tabs[0]
        #expect(tab.box.width == Tokens.tabMaxWidth)
        let close = try #require(tab.close)
        #expect(close.width == GMIconSize.small)
        #expect(NSessionTabsPlan(names: [900], closable: false).tabs[0].box.width == Tokens.tabMaxWidth)
        // A little too long: both shrink by the same share.
        let parts = NSessionTabsPlan.parts(name: 180, closable: true)
        #expect(parts.close > GMIconSize.small)
        #expect(parts.close < Tokens.closeSize)
        #expect(abs(parts.close / Tokens.closeSize - parts.name / 180) < 0.0001)
    }

    @Test("an empty strip has no sessions and nothing to scroll")
    func empty() {
        let plan = NSessionTabsPlan(names: [], closable: true)
        #expect(plan.tabs.isEmpty)
        #expect(plan.width == 2 * Tokens.paddingX)
        #expect(plan.hit(at: CGPoint(x: 10, y: 10)) == nil)
    }

    @Test("a click lands on a session or its close button; the gap between two belongs to none")
    func hits() throws {
        let plan = NSessionTabsPlan(names: [60, 40], closable: true)
        let second = plan.tabs[1]
        let close = try #require(second.close)
        #expect(plan.hit(at: CGPoint(x: second.nameLeft, y: 12)) == NSessionTabsPlan.Hit(index: 1, close: false))
        #expect(plan.hit(at: CGPoint(x: close.midX, y: close.midY)) == NSessionTabsPlan.Hit(index: 1, close: true))
        #expect(plan.hit(at: CGPoint(x: close.midX, y: 1)) == NSessionTabsPlan.Hit(index: 1, close: false))
        #expect(plan.hit(at: CGPoint(x: plan.tabs[0].box.maxX + Tokens.gap / 2, y: 12)) == nil)
        #expect(plan.hit(at: CGPoint(x: second.box.minX + 5, y: Tokens.height - 0.5)) == nil)
    }

    @Test("the selected session is the one with the value's key, and a missing tone is dim")
    @MainActor
    func look() {
        let sessions = [
            NSession(key: "dev", name: "dev", icon: .play, tone: .success),
            NSession(key: "old", name: "old", icon: .stop),
        ]
        let look = NSessionTabsLook(sessions: sessions, value: "old", closable: false)
        #expect(look.selected == 1)
        #expect(look.tones == [.success, .textDim])
        #expect(NSessionTabsLook(sessions: sessions, value: nil, closable: false).selected == nil)
        #expect(NSessionTabsLook(sessions: sessions, value: "gone", closable: false).selected == nil)
    }
}
