import CoreGraphics
import NibtreeTokens

/// Where the sessions of an `NSessionTabs` strip go: the flexbox rules of SessionTabs.svelte, before any scrolling.
struct NSessionTabsPlan: Equatable, Sendable {
    /// The strip's `border-bottom: 1px solid`.
    static let line: CGFloat = 1

    /// One session: its whole box, then its icon, name and close button inside it.
    struct Tab: Equatable, Sendable {
        let box: CGRect
        let icon: CGRect
        let nameLeft: CGFloat
        let nameWidth: CGFloat
        /// Nil without a close button. Narrower than its token beside a cut name, as on the web.
        let close: CGRect?
    }

    /// What is under a point: a session, or its close button.
    struct Hit: Equatable, Sendable {
        let index: Int
        let close: Bool
    }

    let tabs: [Tab]
    /// The width of the tabs and the strip's padding: wider than the strip when it scrolls.
    let width: CGFloat

    /// `names` are the full widths of the sessions' names.
    init(names: [CGFloat], closable: Bool) {
        let height = GMSessionTabsTokens.height - Self.line
        // A session's content stands above its own bottom line, selected or not.
        let middle = (height - GMSessionTabsTokens.indicator) / 2
        let side = GMIconSize.small
        var x = GMSessionTabsTokens.paddingX
        var tabs: [Tab] = []
        for name in names {
            let parts = Self.parts(name: name, closable: closable)
            let iconLeft = x + GMSessionTabsTokens.tabPaddingLeft
            let nameLeft = iconLeft + side + GMSessionTabsTokens.tabGap
            var end = nameLeft + parts.name
            var close: CGRect?
            if closable {
                let size = GMSessionTabsTokens.closeSize
                let box = CGRect(
                    x: end + GMSessionTabsTokens.tabGap, y: middle - size / 2, width: parts.close, height: size)
                end = box.maxX
                close = box
            }
            let box = CGRect(x: x, y: 0, width: end + GMSessionTabsTokens.tabPaddingRight - x, height: height)
            tabs.append(
                Tab(
                    box: box, icon: CGRect(x: iconLeft, y: middle - side / 2, width: side, height: side),
                    nameLeft: nameLeft, nameWidth: parts.name, close: close))
            x = box.maxX + GMSessionTabsTokens.gap
        }
        self.tabs = tabs
        width = (tabs.last?.box.maxX ?? GMSessionTabsTokens.paddingX) + GMSessionTabsTokens.paddingX
    }

    /// The widths a name and the close button get in a session at most `tabMaxWidth` wide. What does not fit comes off
    /// both in proportion to their widths (`flex-shrink: 1`), but a button never gets narrower than its icon.
    static func parts(name: CGFloat, closable: Bool) -> (name: CGFloat, close: CGFloat) {
        let gap = GMSessionTabsTokens.tabGap
        let close = closable ? GMSessionTabsTokens.closeSize : 0
        let taken = GMSessionTabsTokens.tabPaddingLeft + GMIconSize.small + gap + (closable ? gap : 0)
            + GMSessionTabsTokens.tabPaddingRight
        let room = GMSessionTabsTokens.tabMaxWidth - taken
        let over = name + close - room
        guard over > 0 else {
            return (name, close)
        }
        let least = closable ? GMIconSize.small : 0
        let left = max(least, close - over * close / (name + close))
        return (room - left, left)
    }

    /// What is at `point` of the scrolled content; nil between the sessions and past them.
    func hit(at point: CGPoint) -> Hit? {
        guard let index = tabs.firstIndex(where: { $0.box.contains(point) }) else {
            return nil
        }
        return Hit(index: index, close: tabs[index].close?.contains(point) ?? false)
    }
}
