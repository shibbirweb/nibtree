import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// Notification.svelte's kinds (toastModel.ts) and its box rules.
@Suite("Notification")
@MainActor
struct NotificationTests {
    private func look(
        detail: String? = nil, source: String? = nil, time: String? = nil, linked: Bool = false,
        variant: NNotificationVariant = .balloon, unread: Bool = false, closes: Bool = false
    ) -> NNotificationLook {
        NNotificationLook(
            kind: .info, title: "Pushed", detail: detail, source: source, time: time, linked: linked,
            variant: variant, unread: unread, closes: closes)
    }

    /// Equal but for the last bits of a sum of fractions.
    private func near(_ value: CGFloat, _ expected: CGFloat) -> Bool {
        abs(value - expected) < 0.001
    }

    @Test("each kind has toastModel's icon, tone and name")
    func kinds() {
        #expect(NNotificationKind.allCases.map(\.icon) == [.info, .circleCheck, .alert, .circleAlert])
        #expect(NNotificationKind.allCases.map(\.tone) == [.accent, .success, .warning, .danger])
        #expect(NNotificationKind.allCases.map(\.label) == ["Info", "Done", "Warning", "Error"])
    }

    @Test("the detail breaks at every newline, and a last newline adds no line")
    func paragraphs() {
        #expect(NNotificationLook.paragraphs("") == [])
        #expect(NNotificationLook.paragraphs("one\ntwo\n") == ["one", "two"])
        #expect(NNotificationLook.paragraphs("one\n\ntwo") == ["one", "", "two"])
    }

    @Test("a balloon is the token's width at most, and narrower when it has less room")
    func balloonWidth() {
        #expect(look().geometry(width: nil, link: nil).size.width == GMNotificationTokens.width)
        #expect(look().geometry(width: 600, link: nil).size.width == GMNotificationTokens.width)
        #expect(look().geometry(width: 250, link: nil).size.width == 250)
    }

    @Test("a plain balloon is its title line, or the icon if taller, inside the padding and border")
    func balloonHeight() {
        let place = look().geometry(width: nil, link: nil)
        let title = NNotificationLook.line(NNotificationLook.titleFont).height
        let content = max(title, NIconSize.large.points)
        #expect(near(place.size.height, content + 2 * (GMNotificationTokens.paddingY + NNotificationLook.cssBorder)))
    }

    @Test("the close button keeps its room even while it is hidden")
    func closeRoom() {
        let open = look().geometry(width: nil, link: nil)
        let closing = look(closes: true).geometry(width: nil, link: nil)
        #expect(open.closeAt == nil)
        #expect(near(open.bodyWidth - closing.bodyWidth, GMIconButtonTokens.microSize + GMNotificationTokens.gap))
        let end = GMNotificationTokens.width - NNotificationLook.cssBorder - GMNotificationTokens.paddingRight
        #expect(near(closing.closeAt?.x ?? 0, end - GMIconButtonTokens.microSize))
    }

    @Test("an unread dot sits at the end of the title's line")
    func dot() {
        let place = look(unread: true).geometry(width: nil, link: nil)
        #expect(near(place.dot?.maxX ?? 0, place.bodyX + place.bodyWidth))
        #expect(place.dot?.width == GMNotificationTokens.dot)
    }

    @Test("a row has no border and the row padding, and a time follows the source on its line")
    func row() {
        let place = look(source: "nibtree", time: "5 min ago", variant: .row).geometry(width: 360, link: nil)
        #expect(place.size.width == 360)
        #expect(place.top == GMNotificationTokens.rowPaddingY)
        #expect(place.timeAt.y == place.sourceTop)
        #expect(place.timeAt.x > place.bodyX)
    }

    @Test("the detail is as tall as its lines, up to the token")
    func detail() {
        let line = NNotificationLook.line(NNotificationLook.bodyFont).height
        let short = look(detail: "one\ntwo").geometry(width: nil, link: nil)
        #expect(near(short.detailHeight, 2 * line))
        let long = Array(repeating: "line", count: 40).joined(separator: "\n")
        #expect(look(detail: long).geometry(width: nil, link: nil).detailHeight == GMNotificationTokens.detailMaxHeight)
        #expect(look(detail: long).scrolls)
        #expect(!look(detail: "one").scrolls)
    }
}
