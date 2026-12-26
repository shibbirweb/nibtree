import AppKit
import NibtreeKit
import NibtreeTokens
import NibtreeUI
import Testing

@testable import NibtreeScreens

/// The bars and panels of a real window, by what their buttons, menus and commands do to it.
@MainActor
@Suite("Window shell", .serialized, .timeLimit(.minutes(1)))
struct ShellTests {
    private func openWindow() async throws -> MainWindow {
        let client = CoreClient(
            transport: AnsweringCore(["open_workspace": #"{"root":"/x/é","name":"é","repos":[]}"#]))
        try client.start()
        let window = MainWindow(
            named: "Shell", client: client, windowLabel: "shell \(UUID().uuidString)", isPicture: true)
        window.appearance = NSAppearance(named: .aqua)
        await window.store.open(folderPath: "/x/é")
        return window
    }

    /// The color at a point of the window's content, once SwiftUI has caught up.
    private func color(at point: CGPoint, of window: MainWindow) async throws -> NSColor {
        try await Task.sleep(for: .milliseconds(300))
        let picture = try WindowPicture.draw(window)
        let scale = WindowPicture.scale
        let pixel = try #require(picture.colorAt(x: Int(point.x * scale), y: Int(point.y * scale)))
        return try #require(pixel.usingColorSpace(.sRGB))
    }

    private func isSame(_ left: NSColor, _ right: NSColor) -> Bool {
        abs(left.redComponent - right.redComponent) < 0.01 && abs(left.greenComponent - right.greenComponent) < 0.01
            && abs(left.blueComponent - right.blueComponent) < 0.01
    }

    @Test("every icon of the bars is one of the library's")
    func icons() {
        var inputs = ActivityInputs()
        for doNotDisturb in [false, true] {
            inputs.doNotDisturb = doNotDisturb
            for activity in Activity.allCases {
                #expect(GMIconName(rawValue: inputs.item(activity).icon) != nil, "\(activity)")
            }
        }
        #expect(Set(ActivitySlot.allCases.map(\.rawValue)) == Set(NActivitySlot.allCases.map(\.rawValue)))
        #expect(Set(ProjectColor.allCases.map(\.rawValue)).isSubset(of: Set(NProjectTint.allCases.map(\.rawValue))))
    }

    @Test("the commands of the View menu show and hide the bars and the sidebar, and check their marks")
    func commands() async throws {
        let window = try await openWindow()
        defer { window.close() }
        let isChecked = { (command: CommandId) in MenuState(window.menuInputs)[command]?.isChecked }
        #expect(isChecked(.viewChanges) == true)
        #expect(isChecked(.viewSidebar) == true)
        window.commands.run(.viewSidebar)
        #expect(window.settings.state.leftPanel == nil)
        #expect(isChecked(.viewChanges) == false)
        window.commands.run(.viewChanges)
        #expect(window.settings.state.leftPanel == .changes)
        // Shown already, it stays, as in the current app.
        window.commands.run(.viewChanges)
        #expect(window.settings.state.leftPanel == .changes)
        window.commands.run(.viewLeftActivityBar)
        window.commands.run(.viewRightActivityBar)
        #expect(isChecked(.viewLeftActivityBar) == false)
        #expect(isChecked(.viewRightActivityBar) == false)
    }

    @Test("the menu of an icon moves it with its panel, and puts everything back")
    func menu() async throws {
        let window = try await openWindow()
        defer { window.close() }
        let settings = window.settings
        func items() -> [NMenuItem] {
            var inputs = ActivityInputs()
            inputs.layout = settings.state.activityLayout
            return WindowActivityBar.items(inputs.menu(of: .changes), of: .changes, settings)
        }
        func command(_ label: String) throws -> NMenuCommand {
            let commands = items().compactMap { item -> NMenuCommand? in
                if case .command(let command) = item { command } else { nil }
            }
            return try #require(commands.first { $0.label == label })
        }
        #expect(items().count == 6)
        #expect(try command("Move to Left Top").disabled)
        #expect(try command("Reset Positions").disabled)
        try command("Move to Right Bottom").action()
        #expect(settings.state.activityLayout[.rightBottom] == [.notifications, .changes])
        #expect(settings.state.panels == PanelSlots(left: nil, right: .changes, isRightOpen: true))
        #expect(try command("Move to Right Bottom").disabled)
        try command("Reset Positions").action()
        #expect(settings.state.activityLayout == .usual)
        #expect(settings.state.leftPanel == .changes)
    }

    @Test("rounded panels stand on the window's color, flat ones do not, and the change comes at once")
    func looks() async throws {
        let window = try await openWindow()
        defer { window.close() }
        window.settings.set(Preferences.projectColorHeader, to: false)
        // In the gap between the left panel and the editors, and in that panel.
        let gap = CGPoint(x: 44 + 6 + 260 + 3, y: 600)
        let panel = CGPoint(x: 200, y: 600)
        let header = CGPoint(x: 700, y: 3)
        let frame = try await color(at: gap, of: window)
        let inside = try await color(at: panel, of: window)
        let top = try await color(at: header, of: window)
        #expect(!isSame(frame, inside))
        #expect(isSame(frame, top))
        window.settings.set(Preferences.roundedPanels, to: false)
        let flatTop = try await color(at: header, of: window)
        #expect(!isSame(frame, flatTop))
        // The project's color is strongest in the top left corner.
        let corner = CGPoint(x: 2, y: 2)
        let plain = try await color(at: corner, of: window)
        window.settings.set(Preferences.projectColorHeader, to: true)
        let colored = try await color(at: corner, of: window)
        #expect(!isSame(plain, colored))
    }

    @Test("panels wider than the smallest window give way, and keep their saved sizes")
    func narrow() async throws {
        let window = try await openWindow()
        defer { window.close() }
        // In light, panels and editors have one color.
        window.appearance = NSAppearance(named: .darkAqua)
        window.settings.update { state in
            state.leftWidth = 2000
            state.rightWidth = 2000
        }
        window.setContentSize(MainWindow.smallestSize)
        // Both bars and the editors are still there: the middle is the editor's color, not a panel's.
        let editor = try await color(at: CGPoint(x: 400, y: 560), of: window)
        let panel = try await color(at: CGPoint(x: 100, y: 560), of: window)
        #expect(!isSame(editor, panel))
        #expect(window.settings.state.leftWidth == 2000)
        #expect(window.settings.state.rightWidth == 2000)
    }
}
