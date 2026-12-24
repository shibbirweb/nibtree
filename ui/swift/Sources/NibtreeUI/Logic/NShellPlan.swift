import CoreGraphics
import NibtreeTokens

/// Panel sizes in the app shell (ui/web logic/shellLayout.ts): a side panel may grow until the editor area would get
/// narrower than its minimum, and the bottom panel until the editors would get shorter than theirs. A panel never
/// shrinks below its own minimum.
enum NShellMath {
    /// The largest width a side panel may take next to the other side panel.
    static func sidePanelMax(
        body: CGFloat, bars: CGFloat, otherPanel: CGFloat, minMain: CGFloat, minPanel: CGFloat
    ) -> CGFloat {
        max(minPanel, (body - bars - minMain - otherPanel).rounded())
    }

    /// The largest height the bottom panel may take.
    static func bottomPanelMax(main: CGFloat, minEditorHeight: CGFloat, minPanel: CGFloat) -> CGFloat {
        max(minPanel, (main - minEditorHeight).rounded())
    }

    /// A stored size kept within the current limits; an unmeasured shell (max 0) keeps the stored size.
    static func clampPanel(_ size: CGFloat, min minPanel: CGFloat, max maxPanel: CGFloat) -> CGFloat {
        maxPanel <= 0 ? max(minPanel, size) : min(max(size, minPanel), max(minPanel, maxPanel))
    }
}

/// A panel of the app shell whose size the user drags.
enum NShellPanel: Hashable, Sendable {
    case sidebar, right, bottom
}

/// The shell's middle row as its props give it: the look and each shown panel's stored size (nil when left out or
/// hidden).
struct NShellPlan: Equatable, Sendable {
    /// The line a flat panel has at its edge toward the editors, inside its box like the web's border.
    static let line: CGFloat = 1

    var rounded = false
    var sidebar: CGFloat?
    var right: CGFloat?
    var bottom: CGFloat?

    /// The room between two rounded boxes; flat ones touch.
    var gap: CGFloat { rounded ? GMAppShellTokens.panelGap : 0 }

    /// The room between a panel and the editors: the gap, or the one point a flat look's handle takes.
    var seam: CGFloat { rounded ? GMAppShellTokens.panelGap : 1 }

    /// Where everything goes in a row this big, between bars this wide (nil: no bar), from the row's top left corner.
    func places(in size: CGSize, leftBar: CGFloat? = nil, rightBar: CGFloat? = nil) -> NShellPlaces {
        var places = NShellPlaces(plan: self)
        let bars = (leftBar ?? 0) + (rightBar ?? 0)
        let (minSide, minMain) = (GMPanelMin.sidebar, GMAppShellTokens.minMain)
        func sideMax(beside other: CGFloat) -> CGFloat {
            size.width > 0
                ? NShellMath.sidePanelMax(
                    body: size.width, bars: bars, otherPanel: other, minMain: minMain, minPanel: minSide) : 0
        }
        // The left panel gives way to the right one's stored width, which then gives way to the left one's shown.
        places.sidebarMax = sideMax(beside: right.map { max(minSide, $0) } ?? 0)
        let sidebarWidth = sidebar.map { NShellMath.clampPanel($0, min: minSide, max: places.sidebarMax) }
        places.rightMax = sideMax(beside: sidebarWidth ?? 0)
        let rightWidth = right.map { NShellMath.clampPanel($0, min: minSide, max: places.rightMax) }

        let height = max(0, size.height - gap)
        // The bars are flush with the window's edges, past the rounded look's padding.
        var left = gap
        if let leftBar {
            places.leftBar = CGRect(x: 0, y: 0, width: leftBar, height: height)
            left = leftBar + gap
        }
        if let sidebarWidth {
            places.sidebar = CGRect(x: left, y: 0, width: sidebarWidth, height: height)
            left += sidebarWidth + seam
        }
        let end = (rightBar ?? 0) + gap + (rightWidth.map { $0 + seam } ?? 0)
        let mainWidth = max(0, size.width - left - end)
        var after = left + mainWidth
        if let rightWidth {
            places.right = CGRect(x: after + seam, y: 0, width: rightWidth, height: height)
            after += seam + rightWidth
        }
        if let rightBar {
            places.rightBar = CGRect(x: after + gap, y: 0, width: rightBar, height: height)
        }

        let minBottom = GMPanelMin.bottom
        places.bottomMax = height > 0
            ? NShellMath.bottomPanelMax(
                main: height, minEditorHeight: GMAppShellTokens.minEditorHeight, minPanel: minBottom) : 0
        var editorHeight = height
        if let bottom {
            let shown = NShellMath.clampPanel(bottom, min: minBottom, max: places.bottomMax)
            editorHeight = max(0, height - seam - shown)
            places.bottom = CGRect(x: left, y: editorHeight + seam, width: mainWidth, height: shown)
        }
        places.editor = CGRect(x: left, y: 0, width: mainWidth, height: editorHeight)
        return places
    }
}

/// Where the shell's middle row puts its bars, panels and editors, and how far each panel may grow. The layout, the
/// canvas and the handles all read it, so they always agree.
struct NShellPlaces: Equatable, Sendable {
    var plan = NShellPlan()
    var leftBar: CGRect?
    var sidebar: CGRect?
    var editor = CGRect.zero
    var bottom: CGRect?
    var right: CGRect?
    var rightBar: CGRect?
    var sidebarMax: CGFloat = 0
    var rightMax: CGFloat = 0
    var bottomMax: CGFloat = 0

    func box(of panel: NShellPanel) -> CGRect? {
        switch panel {
        case .sidebar: sidebar
        case .right: right
        case .bottom: bottom
        }
    }

    /// A flat panel's line at its edge toward the editors.
    func line(of panel: NShellPanel) -> CGRect? {
        guard !plan.rounded, let box = box(of: panel) else {
            return nil
        }
        let line = NShellPlan.line
        return switch panel {
        case .sidebar: CGRect(x: box.maxX - line, y: box.minY, width: line, height: box.height)
        case .right: CGRect(x: box.minX, y: box.minY, width: line, height: box.height)
        case .bottom: CGRect(x: box.minX, y: box.minY, width: box.width, height: line)
        }
    }

    /// The room a panel's content gets: its box without its line.
    func content(of panel: NShellPanel) -> CGRect? {
        guard let box = box(of: panel) else {
            return nil
        }
        let line = plan.rounded ? 0 : NShellPlan.line
        return switch panel {
        case .sidebar: CGRect(x: box.minX, y: box.minY, width: box.width - line, height: box.height)
        case .right: CGRect(x: box.minX + line, y: box.minY, width: box.width - line, height: box.height)
        case .bottom: CGRect(x: box.minX, y: box.minY + line, width: box.width, height: box.height - line)
        }
    }

    /// The one point across that a panel's resize handle takes, between the panel and the editors. In a rounded look's
    /// gap the web's handle starts at the gap's start, so its bar sits a little before the gap's middle.
    func handle(of panel: NShellPanel) -> CGRect? {
        guard let box = box(of: panel) else {
            return nil
        }
        let inset = plan.rounded ? (GMResizeHandleTokens.hitArea - 1) / 2 : 0
        return switch panel {
        case .sidebar: CGRect(x: box.maxX + inset, y: box.minY, width: 1, height: box.height)
        case .right: CGRect(x: box.minX - plan.seam + inset, y: box.minY, width: 1, height: box.height)
        case .bottom: CGRect(x: box.minX, y: box.minY - plan.seam + inset, width: box.width, height: 1)
        }
    }

    /// The largest size a panel may be dragged to.
    func limit(of panel: NShellPanel) -> CGFloat {
        switch panel {
        case .sidebar: sidebarMax
        case .right: rightMax
        case .bottom: bottomMax
        }
    }

    /// The size a panel is shown at, which may be less than the stored one; nil before the first layout.
    func size(of panel: NShellPanel) -> CGFloat? {
        box(of: panel).map { panel == .bottom ? $0.height : $0.width }
    }
}
