import AppKit
import NibtreeKit
import NibtreeUI
import Testing

@testable import NibtreeScreens

/// Windows that take the settings from the real core's files. `WindowControllerTests.swift` has more of this suite: they
/// share the files and the fonts, so they run one after the other.
@MainActor
@Suite("Main window and the settings", .serialized, .timeLimit(.minutes(1)))
struct WindowSettingsTests {
    func eventually(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<500 where !condition() {
            try? await Task.sleep(for: .milliseconds(20))
        }
        return condition()
    }

    @Test("opens in the theme and fonts of the settings, and follows a change in another window")
    func follows() async throws {
        let client = try AppCore.client()
        try await client.saveConfig(
            configName: .settings,
            value: .object(["theme": .string("dark"), "editorFontFamily": .string("'Courier New'")]))
        let one = MainWindow(named: "One", client: client, windowLabel: "settings window one")
        let two = MainWindow(named: "Two", client: client, windowLabel: "settings window two")
        #expect(!one.isVisible)
        await one.show()
        #expect(one.isVisible)
        #expect(one.appearance?.name == .darkAqua)
        #expect(NTypography.monoFamily == "Courier New")
        await two.show()
        two.settings.set(Preferences.theme, to: .light)
        #expect(await eventually { two.appearance?.name == .aqua && one.appearance?.name == .aqua })
        two.settings.set(Preferences.theme, to: .system)
        #expect(await eventually { two.appearance == nil && one.appearance == nil })
        // A window that closes right after a change still writes it.
        two.settings.set(Preferences.tabSize, to: 8)
        two.close()
        await two.saveSettings()
        #expect(try await client.loadConfig(configName: .settings)?["tabSize"] == .number(8))
        one.close()
        await one.saveSettings()
        try await client.saveConfig(configName: .settings, value: .object([:]))
        NTypography.use(codeFont: nil)
    }

    @Test("shows with the defaults when the core does not answer")
    func silent() async {
        let window = MainWindow(named: "Silent", client: CoreClient(transport: SilentCore()))
        await window.show()
        #expect(window.isVisible)
        #expect(window.appearance == nil)
        window.close()
    }
}
