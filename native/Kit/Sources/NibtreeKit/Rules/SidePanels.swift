/// A panel at the side of the window. Each opens on the side its icon is on.
public enum SidePanel: String, SettingWord {
    case changes, branches, scripts, files, ai, notifications

    public var activity: Activity {
        switch self {
        case .changes: .changes
        case .branches: .branches
        case .scripts: .scripts
        case .files: .files
        case .ai: .ai
        case .notifications: .notifications
        }
    }
}

/// What each side shows (`src/lib/stores/sidePanels.ts`): the left one a panel or none, the right one a panel while it
/// is open. `right` is kept while it is closed, so that it opens on the same panel.
public struct PanelSlots: Hashable, Sendable {
    public var left: SidePanel?
    public var right: SidePanel
    public var isRightOpen: Bool

    public init(left: SidePanel?, right: SidePanel, isRightOpen: Bool) {
        self.left = left
        self.right = right
        self.isRightOpen = isRightOpen
    }

    /// The panel that a side shows now.
    public subscript(side: WindowSide) -> SidePanel? {
        switch side {
        case .left: left
        case .right: isRightOpen ? right : nil
        }
    }

    public var shown: Set<SidePanel> {
        Set(WindowSide.allCases.compactMap { self[$0] })
    }

    public mutating func show(_ panel: SidePanel, in layout: ActivityLayout) {
        switch layout.side(of: panel.activity) {
        case .left:
            left = panel
        case .right:
            right = panel
            isRightOpen = true
        }
    }

    public mutating func hide(_ panel: SidePanel) {
        if left == panel {
            left = nil
        }
        if right == panel {
            isRightOpen = false
        }
    }

    /// A click on the panel's icon: hides it when it is shown, else shows it on its side.
    public mutating func toggle(_ panel: SidePanel, in layout: ActivityLayout) {
        if shown.contains(panel) {
            hide(panel)
        } else {
            show(panel, in: layout)
        }
    }

    /// After icons moved: a shown panel goes along with its icon and replaces what the other side showed.
    public mutating func follow(_ layout: ActivityLayout) {
        let before = self
        for side in WindowSide.allCases {
            if let panel = before[side], layout.side(of: panel.activity) != side {
                hide(panel)
                show(panel, in: layout)
            }
        }
        // A closed right side keeps a panel to open with: one whose icon is on the right, if there is one.
        if !isRightOpen, layout.side(of: right.activity) != .right {
            right = layout.firstPanel(on: .right) ?? right
        }
    }
}

extension ActivityLayout {
    /// The first panel whose icon is on a side, the top group first.
    public func firstPanel(on side: WindowSide) -> SidePanel? {
        ActivitySlot.allCases.filter { $0.side == side }.flatMap { self[$0] }.compactMap(\.panel).first
    }
}

/// What the bars, the header and the menu do with the panels (`settings.svelte.ts`).
extension WindowState {
    public var panels: PanelSlots {
        get { PanelSlots(left: leftPanel, right: rightPanel, isRightOpen: isRightOpen) }
        set {
            leftPanel = newValue.left
            rightPanel = newValue.right
            isRightOpen = newValue.isRightOpen
        }
    }

    public mutating func showPanel(_ panel: SidePanel) {
        panels.show(panel, in: activityLayout)
    }

    public mutating func hidePanel(_ panel: SidePanel) {
        panels.hide(panel)
    }

    public mutating func togglePanel(_ panel: SidePanel) {
        panels.toggle(panel, in: activityLayout)
    }

    /// View > Sidebar: hides the left side, or shows the first panel whose icon is there.
    public mutating func toggleLeftSide() {
        leftPanel = leftPanel == nil ? activityLayout.firstPanel(on: .left) : nil
    }

    public mutating func toggleActivityBar(_ side: WindowSide) {
        switch side {
        case .left: isLeftBarVisible.toggle()
        case .right: isRightBarVisible.toggle()
        }
    }

    /// An open panel goes along with its icon.
    public mutating func moveActivity(_ activity: Activity, to slot: ActivitySlot, at index: Int? = nil) {
        activityLayout.move(activity, to: slot, at: index)
        panels.follow(activityLayout)
    }

    public mutating func resetActivityLayout() {
        activityLayout = .usual
        panels.follow(activityLayout)
    }
}
