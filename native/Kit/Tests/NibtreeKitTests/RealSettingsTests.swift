import Foundation
import Testing

@testable import NibtreeKit

/// The settings store on the real core and its files. In the same suite as the client's own tests of the settings, so
/// that they run one after the other.
extension RealCoreTests {
    /// Puts text into a settings file, as someone's editor would.
    private func write(_ text: String, to file: String) throws {
        try FileManager.default.createDirectory(at: RealCore.settingsFolder, withIntermediateDirectories: true)
        try RealCore.write(text, to: RealCore.settingsFolder.appendingPathComponent(file).path)
    }

    private func text(of file: String) throws -> String {
        try String(contentsOf: RealCore.settingsFolder.appendingPathComponent(file), encoding: .utf8)
    }

    @Test("tells where the settings are, and the name of the system")
    func systemInfo() async throws {
        let client = try RealCore.client()
        #expect(try await client.configDir().hasSuffix("/\(AppInfo.settingsFolderName)"))
        var check = ReplyCheck("os_info", leftOut: ["version": "some systems have none"])
        let info = try await check.run(client, [:], as: OsInfo.self)
        #expect(check.problems == [])
        #expect(!info.name.isEmpty)
        #expect(try await client.osInfo() == info)
    }

    @MainActor
    @Test("two windows that change different settings at once keep both, on the screen and in the file")
    func twoWindows() async throws {
        let client = try RealCore.client()
        try RealCore.removeSettings()
        try write(#"{"ünïcode 日本":[1,2.5,null],"tabSize":8}"#, to: "settings.json")
        let one = SettingsStore(client: client, windowLabel: "settings one")
        let two = SettingsStore(client: client, windowLabel: "settings two")
        await one.load()
        await two.load()
        #expect(one.preferences[Preferences.tabSize] == 8)
        one.set(Preferences.darkColorTheme, to: "dracula")
        one.update { state in
            state.leftWidth = 400
            state.moveActivity(.scripts, to: .rightBottom, at: 0)
        }
        two.set(Preferences.uiFontSize, to: 15)
        two.update { $0.recentFolders = ["/é"] }
        async let first: Void = one.flush()
        async let second: Void = two.flush()
        _ = await (first, second)
        #expect(await eventually { one.preferences == two.preferences && one.state.recentFolders == ["/é"] })
        // Where the icons are is for all windows; which panels are open and how wide is each one's own.
        #expect(await eventually { two.state.activityLayout == one.state.activityLayout })
        #expect(two.state.activityLayout[.rightBottom] == [.scripts, .notifications])
        #expect(one.preferences[Preferences.uiFontSize] == 15)
        #expect(two.preferences[Preferences.darkColorTheme] == "dracula")
        #expect(two.state.leftWidth == 260)

        let file = try text(of: "settings.json")
        for part in [#""ünïcode 日本""#, #""tabSize": 8"#, #""uiFontSize": 15"#, #""darkColorTheme": "dracula""#] {
            #expect(file.contains(part), "\(part)")
        }
        // Only what someone changed is written.
        #expect(!file.contains("wordWrap"))
        let again = SettingsStore(client: client, windowLabel: "settings three")
        await again.load()
        #expect(again.preferences == one.preferences)
        #expect(again.state.leftWidth == 400)
        #expect(again.state.activityLayout == one.state.activityLayout)
        for (store, label) in [(one, "settings one"), (two, "settings two"), (again, "settings three")] {
            await store.close()
            client.releaseWindow(label)
        }
    }

    @MainActor
    @Test("a file that is no JSON stays as it is, an empty one is as good as none")
    func brokenFiles() async throws {
        let client = try RealCore.client()
        try RealCore.removeSettings()
        let typo = "{ \"theme\": \"dark\", }"
        try write(typo, to: "settings.json")
        try write("  \n", to: "state.json")
        let store = SettingsStore(client: client, windowLabel: "settings broken")
        await store.load()
        #expect(store.problem?.title == "settings.json could not be read")
        #expect(store.loadErrors[.settings]?.contains("is not valid JSON") == true)
        #expect(store.loadErrors[.state] == nil)
        store.set(Preferences.theme, to: .light)
        store.update { $0.recentFolders = ["/a"] }
        await store.close()
        #expect(try text(of: "settings.json") == typo)
        #expect(try text(of: "state.json").contains("/a"))
        // Corrected by hand, then read again.
        try write(#"{"theme":"dark","darkColorTheme":"no-such-theme"}"#, to: "settings.json")
        await store.reload(.settings)
        #expect(store.problem == nil)
        #expect(store.preferences[Preferences.theme] == .dark)
        #expect(store.preferences[Preferences.darkColorTheme] == ColorTheme.usualDark)
        client.releaseWindow("settings broken")
    }
}
