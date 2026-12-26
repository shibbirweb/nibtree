import NibtreeTokens
import SwiftUI

extension NNotificationKind {
    /// toastModel.ts's `kindIcon`: i, a check, a triangle or a mark in a circle.
    public var icon: GMIconName {
        switch self {
        case .info: .info
        case .success: .circleCheck
        case .warning: .alert
        case .error: .circleAlert
        }
    }

    /// toastModel.ts's `kindTone`: the icon's color.
    public var tone: NText.Tone {
        switch self {
        case .info: .accent
        case .success: .success
        case .warning: .warning
        case .error: .danger
        }
    }

    /// toastModel.ts's `kindLabel`: the kind's name, read with the message.
    public var label: String {
        switch self {
        case .info: "Info"
        case .success: "Done"
        case .warning: "Warning"
        case .error: "Error"
        }
    }
}

/// A notification's fonts, sizes and words, worked out once from its props as Notification.svelte's classes do.
struct NNotificationLook: Sendable {
    let kind: NNotificationKind
    let balloon: Bool
    let unread: Bool
    let closes: Bool
    let linked: Bool
    let title: String
    let source: String?
    /// The row's time, already in words ("5 min ago"); nil in a balloon.
    let time: String?
    /// The detail's paragraphs: `white-space: pre-wrap` breaks at every newline, and a last newline adds no line.
    let paragraphs: [String]
    let state = NNotificationState()

    /// Notification.svelte's `1px solid` border around a balloon.
    nonisolated static let cssBorder = 1.0
    nonisolated static var titleFont: NTypography.FontKey {
        NTypography.FontKey(GMTextStyles.body, weight: .semibold)
    }
    nonisolated static var bodyFont: NTypography.FontKey { NTypography.FontKey(GMTextStyles.body) }
    nonisolated static let smallFont = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.small)
    /// The `.head` and `.source` gaps (`--space-4`) and the `.actions` padding on top (`--space-1`).
    nonisolated static let wordGap = GMSpace.s4
    nonisolated static let actionsTop = GMSpace.s1
    nonisolated static let closeSize = GMIconButtonTokens.microSize

    init(
        kind: NNotificationKind, title: String, detail: String?, source: String?, time: String?, linked: Bool,
        variant: NNotificationVariant, unread: Bool, closes: Bool
    ) {
        self.kind = kind
        self.title = title
        self.source = source.flatMap { $0.isEmpty ? nil : $0 }
        self.time = time
        self.linked = linked
        balloon = variant == .balloon
        self.unread = unread
        self.closes = closes
        paragraphs = Self.paragraphs(detail ?? "")
    }

    static func paragraphs(_ detail: String) -> [String] {
        if detail.isEmpty {
            return []
        }
        var parts = detail.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if parts.count > 1, parts.last == "" {
            parts.removeLast()
        }
        return parts
    }

    var border: CGFloat { balloon ? Self.cssBorder : 0 }
    var paddingY: CGFloat { balloon ? GMNotificationTokens.paddingY : GMNotificationTokens.rowPaddingY }
    var paddingLeft: CGFloat { balloon ? GMNotificationTokens.paddingLeft : GMNotificationTokens.rowPaddingLeft }
    var paddingRight: CGFloat { balloon ? GMNotificationTokens.paddingRight : GMNotificationTokens.rowPaddingRight }
    var iconPoints: CGFloat { NIconSize.large.points }
    /// How far the canvas reaches past the box for the balloon's shadow.
    var reach: CGFloat { balloon ? NPopupBox.reach : 0 }

    /// What VoiceOver reads after the title: the source, the time and the detail.
    var words: String {
        ([source, time].compactMap { $0 } + paragraphs).joined(separator: ", ")
    }

    /// Whether the detail may be taller than the token, so it goes in a scroll view of its own. The body decides it
    /// before the width is known, so it lays the detail out at `scrollProbe`, narrower than a balloon's text: a detail
    /// that fits after all only costs the scroll view, and one cut in a narrower row is the rare miss.
    @MainActor
    var scrolls: Bool {
        CGFloat(detailLines(width: Self.scrollProbe).count) * Self.line(Self.bodyFont).height
            > GMNotificationTokens.detailMaxHeight
    }

    nonisolated static let scrollProbe = 200.0

    @MainActor
    static func line(_ font: NTypography.FontKey) -> NLineBox {
        NTextMetrics.lineBox(font, lineHeight: nil)
    }

    @MainActor
    static func layout(_ text: String, _ font: NTypography.FontKey, width: CGFloat?, tabular: Bool = false)
        -> NTextEngine.Layout
    {
        NTextEngine.layout(text, font: font, kerning: 0, tabular: tabular, truncate: false, width: width)
    }

    /// The detail's lines in `width`, every paragraph wrapped on its own.
    @MainActor
    func detailLines(width: CGFloat?) -> [CTLine] {
        paragraphs.flatMap { Self.layout($0, Self.bodyFont, width: width).lines }
    }
}

/// What the notification's layout hands its drawing: where everything went, and the part of its position SwiftUI
/// rounds away (it snaps views to device pixels; WebKit draws text at fractional positions).
final class NNotificationState: @unchecked Sendable {
    var origin = CGPoint.zero
    var geometry: NNotificationGeometry?
}

/// Which part of the notification a subview is.
enum NNotificationPart: LayoutValueKey {
    enum Part {
        case face, link, close, detail
    }

    static let defaultValue = Part.face
}

/// Where a notification's parts go in its box, worked out like Notification.svelte's flexbox: the icon, the body
/// (title and dot, source and time, detail, link) and the close button's room, all at the top.
struct NNotificationGeometry: Sendable {
    var size = CGSize.zero
    var bodyX: CGFloat = 0
    var bodyWidth: CGFloat = 0
    var top: CGFloat = 0
    var title = NTextEngine.Layout(lines: [], width: 0)
    var dot: CGRect?
    var source: NTextEngine.Layout?
    var sourceTop: CGFloat = 0
    var time: NTextEngine.Layout?
    var timeAt = CGPoint.zero
    var detailTop: CGFloat = 0
    /// The detail's shown height: all of it, up to the token.
    var detailHeight: CGFloat = 0
    var linkAt: CGPoint?
    var closeAt: CGPoint?
}

extension NNotificationLook {
    /// The geometry for a box `offer` wide (nil: as wide as it likes; a balloon is the token's width at most), with
    /// the link `link` in size.
    @MainActor
    func geometry(width offer: CGFloat?, link: CGSize?) -> NNotificationGeometry {
        let gap = GMNotificationTokens.gap
        let used = 2 * border + paddingLeft + paddingRight + iconPoints + gap + (closes ? Self.closeSize + gap : 0)
        var place = NNotificationGeometry()
        let width =
            balloon
            ? min(offer ?? GMNotificationTokens.width, GMNotificationTokens.width)
            : offer ?? used + naturalBody(link: link)
        place.bodyWidth = max(0, width - used)
        place.bodyX = border + paddingLeft + iconPoints + gap
        place.top = border + paddingY
        let dotRoom = unread ? GMNotificationTokens.dot + Self.wordGap : 0
        place.title = Self.layout(title, Self.titleFont, width: max(0, place.bodyWidth - dotRoom))
        let head = CGFloat(place.title.lines.count) * Self.line(Self.titleFont).height
        if unread {
            let dot = GMNotificationTokens.dot
            place.dot = CGRect(
                x: place.bodyX + place.bodyWidth - dot, y: place.top + (head - dot) / 2, width: dot, height: dot)
        }
        var y = place.top + head
        if source != nil || time != nil {
            y += GMNotificationTokens.lineGap
            y += sourceRow(&place, top: y)
        }
        if !paragraphs.isEmpty {
            y += GMNotificationTokens.lineGap
            let full = CGFloat(detailLines(width: place.bodyWidth).count) * Self.line(Self.bodyFont).height
            place.detailTop = y
            place.detailHeight = min(full, GMNotificationTokens.detailMaxHeight)
            y += place.detailHeight
        }
        if linked {
            y += GMNotificationTokens.lineGap + Self.actionsTop
            place.linkAt = CGPoint(x: place.bodyX, y: y)
            y += link?.height ?? 0
        }
        let content = max(iconPoints, y - place.top, closes ? Self.closeSize : 0)
        place.size = CGSize(width: width, height: content + 2 * (paddingY + border))
        if closes {
            place.closeAt = CGPoint(x: width - border - paddingRight - Self.closeSize, y: place.top)
        }
        return place
    }

    /// The source and the time, wrapped like `.source`'s `flex-wrap` with its gap both ways; returns the height.
    @MainActor
    private func sourceRow(_ place: inout NNotificationGeometry, top: CGFloat) -> CGFloat {
        let line = Self.line(Self.smallFont).height
        let clock = time.map { Self.layout($0, Self.smallFont, width: nil, tabular: true) }
        place.time = clock
        place.sourceTop = top
        place.timeAt = CGPoint(x: place.bodyX, y: top)
        guard let source else {
            return line
        }
        let words = Self.layout(source, Self.smallFont, width: place.bodyWidth)
        place.source = words
        var height = CGFloat(words.lines.count) * line
        if let clock {
            if words.lines.count == 1, words.width + Self.wordGap + clock.width <= place.bodyWidth {
                place.timeAt.x = place.bodyX + words.width + Self.wordGap
            } else {
                place.timeAt.y = top + height + Self.wordGap
                height += Self.wordGap + line
            }
        }
        return height
    }

    /// The body's width on one line: the widest of the title with its dot, the source with the time, the detail and
    /// the link.
    @MainActor
    private func naturalBody(link: CGSize?) -> CGFloat {
        let dotRoom = unread ? GMNotificationTokens.dot + Self.wordGap : 0
        let words = source.map { Self.layout($0, Self.smallFont, width: nil).width } ?? 0
        let clock = time.map { Self.layout($0, Self.smallFont, width: nil, tabular: true).width } ?? 0
        let detail = paragraphs.map { Self.layout($0, Self.bodyFont, width: nil).width }.max() ?? 0
        return max(
            Self.layout(title, Self.titleFont, width: nil).width + dotRoom,
            words + (words > 0 && clock > 0 ? Self.wordGap : 0) + clock, detail, link?.width ?? 0)
    }
}
