import Testing

@testable import NibtreeKit

/// The cases of `src/lib/stores/sidePanels.test.ts`, and what `settings.svelte.ts` does with them.
@Suite("Side panels")
struct SidePanelsTests {
    private static let start = PanelSlots(left: .changes, right: .files, isRightOpen: true)

    private func layout(_ moves: (Activity, ActivitySlot)...) -> ActivityLayout {
        var layout = ActivityLayout.usual
        for (activity, slot) in moves {
            layout.move(activity, to: slot)
        }
        return layout
    }

    private func toggled(_ panel: SidePanel) -> PanelSlots {
        var slots = Self.start
        slots.toggle(panel, in: .usual)
        return slots
    }

    private func followed(_ slots: PanelSlots, _ layout: ActivityLayout) -> PanelSlots {
        var slots = slots
        slots.follow(layout)
        return slots
    }

    @Test("open on the side of their icon")
    func sides() {
        #expect(ActivityLayout.usual.side(of: .changes) == .left)
        #expect(ActivityLayout.usual.side(of: .notifications) == .right)
        let moved = layout((.changes, .rightBottom))
        #expect(moved.side(of: .changes) == .right)
        var slots = PanelSlots(left: nil, right: .files, isRightOpen: true)
        slots.show(.changes, in: moved)
        #expect(slots == PanelSlots(left: nil, right: .changes, isRightOpen: true))
    }

    @Test("toggle: hide when shown, else show")
    func toggles() {
        #expect(toggled(.changes) == PanelSlots(left: nil, right: .files, isRightOpen: true))
        #expect(toggled(.files) == PanelSlots(left: .changes, right: .files, isRightOpen: false))
        #expect(toggled(.ai) == PanelSlots(left: .changes, right: .ai, isRightOpen: true))
        #expect(toggled(.branches) == PanelSlots(left: .branches, right: .files, isRightOpen: true))
    }

    @Test("tell what is shown, and hide only what is shown")
    func shown() {
        #expect(Self.start.shown == [.changes, .files])
        #expect(PanelSlots(left: .changes, right: .files, isRightOpen: false).shown == [.changes])
        var slots = Self.start
        slots.hide(.ai)
        #expect(slots == Self.start)
    }

    @Test("go along when their icon moves to the other side")
    func follow() {
        let changesRight = layout((.changes, .rightTop))
        #expect(followed(Self.start, changesRight) == PanelSlots(left: nil, right: .changes, isRightOpen: true))
        let filesLeft = layout((.files, .leftBottom))
        #expect(followed(Self.start, filesLeft) == PanelSlots(left: .files, right: .ai, isRightOpen: false))
        // Moving one that is not shown changes nothing on screen.
        #expect(followed(Self.start, layout((.ai, .leftTop))) == Self.start)
    }

    @Test("swap back when the positions are reset")
    func reset() {
        let swapped = layout((.changes, .rightTop), (.files, .leftTop))
        let shown = PanelSlots(left: .files, right: .changes, isRightOpen: true)
        #expect(followed(shown, swapped) == shown)
        #expect(followed(shown, .usual) == Self.start)
    }

    @Test("keep a closed right side ready to open on a panel that lives there")
    func closedSide() {
        let closed = PanelSlots(left: nil, right: .files, isRightOpen: false)
        #expect(followed(closed, layout((.files, .leftTop))).right == .ai)
        #expect(ActivityLayout.usual.firstPanel(on: .left) == .changes)
        #expect(ActivityLayout.usual.firstPanel(on: .right) == .files)
    }

    @Test("every icon but the Log and the terminal opens one")
    func panels() {
        #expect(Activity.allCases.filter { $0.panel == nil } == [.log, .terminal])
        #expect(SidePanel.allCases.allSatisfy { $0.activity.panel == $0 })
    }

    @Test("every panel opens on its side, wherever its icon is, and the other side stays")
    func everyPlace() {
        for panel in SidePanel.allCases {
            for slot in ActivitySlot.allCases {
                var state = WindowState()
                state.panels = PanelSlots(left: nil, right: .files, isRightOpen: false)
                state.moveActivity(panel.activity, to: slot)
                state.showPanel(panel)
                #expect(state.panels[slot.side] == panel, "\(panel) \(slot)")
                #expect(state.panels.shown == [panel], "\(panel) \(slot)")
                // It goes along to each other place and is still the only one.
                for next in ActivitySlot.allCases {
                    state.moveActivity(panel.activity, to: next, at: 0)
                    #expect(state.panels[next.side] == panel && state.panels.shown == [panel], "\(panel) \(next)")
                }
                state.togglePanel(panel)
                #expect(state.panels.shown.isEmpty, "\(panel) \(slot)")
            }
        }
    }

    @Test("the sidebar command hides the left side, and shows the first panel that lives there")
    func sidebar() {
        var state = WindowState()
        state.showPanel(.scripts)
        state.toggleLeftSide()
        #expect(state.leftPanel == nil)
        state.toggleLeftSide()
        #expect(state.leftPanel == .changes)
        // Without a panel icon on the left there is nothing to show.
        for panel in [SidePanel.changes, .branches, .scripts] {
            state.moveActivity(panel.activity, to: .rightTop)
        }
        #expect(state.leftPanel == nil)
        state.toggleLeftSide()
        #expect(state.leftPanel == nil)
        state.resetActivityLayout()
        #expect(state.activityLayout == .usual)
        // Changes went to the right with its icon, in place of Files, and comes back alone.
        #expect(state.panels.shown == [.changes])
        state.toggleActivityBar(.left)
        #expect(!state.isLeftBarVisible && state.isRightBarVisible)
    }

    @Test("the menu's check marks follow the layout")
    func menu() {
        var state = WindowState()
        var inputs = MenuInputs()
        inputs.folderCount = 1
        inputs.read(state)
        #expect(MenuState(inputs)[.viewChanges]?.isChecked == true)
        #expect(MenuState(inputs)[.viewFilesPanel]?.isChecked == true)
        #expect(MenuState(inputs)[.viewSidebar]?.isChecked == true)
        state.hidePanel(.changes)
        state.toggleActivityBar(.right)
        inputs.read(state)
        #expect(MenuState(inputs)[.viewChanges]?.isChecked == false)
        #expect(MenuState(inputs)[.viewSidebar]?.isChecked == false)
        #expect(MenuState(inputs)[.viewLeftActivityBar]?.isChecked == true)
        #expect(MenuState(inputs)[.viewRightActivityBar]?.isChecked == false)
    }
}
