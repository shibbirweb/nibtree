import CoreGraphics
import Testing

@testable import NibtreeUI

/// How the field and the counter share a narrow bar, as CSS flexbox does.
@Suite("FloatingFindBar logic")
struct FloatingFindBarLogicTests {
    typealias Item = NFloatingFindBarLogic.Item
    typealias Widths = NFloatingFindBarLogic.Widths

    private let field = Item(base: 280, edges: 10, least: 10)

    @Test("with room both keep their own width, the counter at least its least")
    func room() {
        let short = NFloatingFindBarLogic.widths(field, Item(base: 40, edges: 12, least: 64), in: 344)
        #expect(short == Widths(first: 280, second: 64))
        let long = NFloatingFindBarLogic.widths(field, Item(base: 102, edges: 12, least: 64), in: 500)
        #expect(long == Widths(first: 280, second: 102))
    }

    @Test("a short counter does not shrink: the field gives all")
    func shortCounter() {
        let widths = NFloatingFindBarLogic.widths(field, Item(base: 40, edges: 12, least: 64), in: 200)
        #expect(widths == Widths(first: 136, second: 64))
    }

    @Test("a long counter gives its share of the shortage, by its content's width")
    func share() {
        // 36 points short: the contents are 270 and 90 wide, so 27 and 9.
        let widths = NFloatingFindBarLogic.widths(field, Item(base: 102, edges: 12, least: 64), in: 346)
        #expect(abs(widths.first - 253) < 0.001)
        #expect(abs(widths.second - 93) < 0.001)
    }

    @Test("the counter stops at its least, the field at its padding and border")
    func least() {
        let counter = Item(base: 102, edges: 12, least: 64)
        #expect(NFloatingFindBarLogic.widths(field, counter, in: 200) == Widths(first: 136, second: 64))
        #expect(NFloatingFindBarLogic.widths(field, counter, in: 20) == Widths(first: 10, second: 64))
    }
}

/// The row and the words of FloatingFindBar.svelte.
@Suite("FloatingFindBar look")
@MainActor
struct FloatingFindBarLookTests {
    @Test("in a wide view the field has its token width and the bar its own")
    func wide() {
        let geometry = NFloatingFindBarLook(query: "error").geometry(room: 640)
        #expect(geometry.size == CGSize(width: 434, height: 32))
        #expect(geometry.field == CGRect(x: 5, y: 4, width: 280, height: 24))
        #expect(geometry.text.minX == 29)
        #expect(geometry.togglesLeft + NFindBarLook.togglesWidth == 282)
        #expect(geometry.counterLeft == 293)
        #expect(geometry.buttons.map(\.minX) == [353, 379, 405])
    }

    @Test("a narrow view keeps the inset on both sides and shrinks the field")
    func narrow() {
        let geometry = NFloatingFindBarLook(query: "error").geometry(room: 320)
        #expect(geometry.size.width == 292)
        #expect(geometry.field.width == 138)
        #expect(geometry.buttons.last?.maxX == 287)
    }

    @Test("a long counter widens the bar")
    func longCounter() {
        let short = NFloatingFindBarLook(query: "error", counter: "2 of 5").geometry(room: 640)
        let long = NFloatingFindBarLook(query: "error", counter: "128400 of 1048200").geometry(room: 640)
        #expect(short.size.width == 434)
        #expect(long.size.width > 434)
        #expect(long.field.width == 280)
    }

    @Test("a view with no room at all still gives boxes that can be drawn")
    func none() {
        let geometry = NFloatingFindBarLook(query: "error").geometry(room: 0)
        #expect(geometry.size.width == 10)
        #expect(geometry.field.width == 10)
        #expect(geometry.text.width == 0)
    }

    @Test("the pointer finds the buttons only")
    func pointer() {
        let geometry = NFloatingFindBarLook(query: "error").geometry(room: 640)
        #expect(geometry.button(at: CGPoint(x: 360, y: 16)) == .previous)
        #expect(geometry.button(at: CGPoint(x: 385, y: 16)) == .next)
        #expect(geometry.button(at: CGPoint(x: 410, y: 16)) == .close)
        #expect(geometry.button(at: CGPoint(x: 100, y: 16)) == nil)
        #expect(geometry.pointerBox.maxX == geometry.togglesLeft)
    }

    @Test("without a query only close can be used")
    func disabled() {
        let empty = NFloatingFindBarLook(query: "")
        #expect(!empty.isEnabled(.previous) && !empty.isEnabled(.next) && empty.isEnabled(.close))
        let look = NFloatingFindBarLook(query: "error")
        #expect(NFloatingFindBarButton.allCases.allSatisfy { look.isEnabled($0) })
    }

    @Test("tooltips: the caller's, else the plain name")
    func titles() {
        let look = NFloatingFindBarLook(query: "", titles: NFloatingFindBarTitles(next: "Next (F3)"))
        #expect(look.title(.next) == "Next (F3)")
        #expect(look.title(.previous) == "Previous Match")
        #expect(look.title(.close) == "Close")
    }
}
