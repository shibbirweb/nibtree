import Testing

@testable import NibtreeKit

/// The words of `activityItems.svelte.ts`.
@Suite("Activity items")
struct ActivityItemsTests {
    @Test("the usual bars with nothing open")
    func usual() {
        let inputs = ActivityInputs()
        #expect(inputs.items(in: .leftTop).map(\.label) == ["Changes", "Branches and Stashes", "Log"])
        #expect(
            Activity.allCases.map { inputs.item($0).title } == [
                "Changes (Shift+Cmd+G)", "Branches and Stashes (Shift+Cmd+E)",
                "Log: commit history and graph (Shift+Cmd+L)",
                "Scripts: run npm, Composer, Make and other project scripts", "Terminal (Ctrl+`)", "Files (Cmd+B)",
                "AI Agents", "No notifications",
            ])
        #expect(Activity.allCases.allSatisfy { !inputs.item($0).isActive && inputs.item($0).badge == 0 })
        #expect(Activity.allCases.filter { inputs.item($0).isSmall } == [.scripts])
    }

    @Test("what is open says how to hide it, and custom keys show")
    func open() {
        var inputs = ActivityInputs()
        inputs.shownPanels = [.changes, .scripts, .notifications]
        inputs.isTerminalOpen = true
        inputs.custom = [.viewChanges: "F5", .viewTerminal: .removed]
        #expect(inputs.item(.changes).title == "Changes (F5), click to hide")
        #expect(inputs.item(.scripts).title == "Scripts, click to hide")
        #expect(inputs.item(.terminal).title == "Terminal, click to hide")
        #expect(inputs.item(.notifications).title == "No notifications")
        #expect(Activity.allCases.filter { inputs.item($0).isActive } == [
            .changes, .scripts, .terminal, .notifications,
        ])
    }

    @Test("counts, their colors and the dot of an agent that waits")
    func badges() {
        var inputs = ActivityInputs()
        inputs.changes = 4000
        #expect(inputs.item(.changes).badge == 4000)
        #expect(inputs.item(.changes).badgeTone == .accent)
        inputs.conflicts = 1
        #expect(inputs.item(.changes).badgeTone == .danger)
        inputs.isAgentWaiting = true
        #expect(inputs.item(.ai).hasDot)
        inputs.shownPanels = [.ai]
        #expect(!inputs.item(.ai).hasDot)
        inputs.notifications = 1
        #expect(inputs.item(.notifications).title == "1 notification")
        inputs.unread = 2
        #expect(inputs.item(.notifications).title == "2 unread problems")
        #expect(inputs.item(.notifications).badgeTone == .warning)
        inputs.hasUnreadError = true
        inputs.doNotDisturb = true
        #expect(inputs.item(.notifications).title == "2 unread problems. Do Not Disturb is on")
        #expect(inputs.item(.notifications).badgeTone == .danger)
        #expect(inputs.item(.notifications).icon == "bell-off")
    }

    @Test("the menu: the slot it is in is off, and so is Reset Positions while nothing has moved")
    func menu() {
        var inputs = ActivityInputs()
        let lines = inputs.menu(of: .terminal)
        #expect(
            lines.map(\.label) == [
                "Move to Left Top", "Move to Left Bottom", "Move to Right Top", "Move to Right Bottom", "",
                "Reset Positions",
            ])
        #expect(lines[1] == .move(.leftBottom, isEnabled: false))
        #expect(lines[2] == .move(.rightTop, isEnabled: true))
        #expect(lines.last == .reset(isEnabled: false))
        inputs.layout.move(.terminal, to: .rightTop)
        #expect(inputs.menu(of: .terminal)[2] == .move(.rightTop, isEnabled: false))
        #expect(inputs.menu(of: .changes).last == .reset(isEnabled: true))
    }

    @Test("a panel's title and the words of its Hide button")
    func headings() {
        #expect(SidePanel.files.heading(workspaceName: "atlas") == "atlas")
        #expect(SidePanel.files.heading(workspaceName: nil) == "Files")
        #expect(SidePanel.branches.heading(workspaceName: "atlas") == "Branches and Stashes")
        #expect(SidePanel.changes.hideTitle([:]) == "Hide (Option+Cmd+B)")
        #expect(SidePanel.files.hideTitle([:]) == "Hide files")
        #expect(SidePanel.ai.hideTitle([:]) == "Hide")
        #expect(SidePanel.ai.resizeLabel == "Resize AI sidebar")
        #expect(SidePanel.files.resizeLabel == "Resize files sidebar")
    }
}
