import Foundation
import Testing

@testable import NibtreeKit

/// The cases of `src/lib/stores/settingsData.test.ts`, most of them in the file that both apps read.
@Suite("Preferences")
struct PreferencesTests {
    @Test("has every key of the current app with its default")
    func defaults() throws {
        let cases = try CaseFile.settings.get()
        #expect(cases.withoutLater(Preferences().json) == cases.defaults)
        #expect(Set(cases.later).isSubset(of: Preferences.names))
        #expect(Preferences.names.count == cases.defaults.count + cases.later.count)
        #expect(Preferences().changedKeys.isEmpty)
    }

    @Test("reads a file as the current app does")
    func cases() throws {
        let cases = try CaseFile.settings.get()
        #expect(cases.cases.count > 20)
        for one in cases.cases {
            let preferences = Preferences(reading: one.file)
            let known = preferences.json.filter { Preferences.names.contains($0.key) }
            #expect(cases.changed(known) == one.reads, "\(one.what)")
            #expect(preferences.unknown == one.unknown ?? [:], "\(one.what)")
            #expect(preferences.changedKeys == Set(one.reads.keys), "\(one.what)")
            // Written and read again it is the same.
            #expect(Preferences(reading: .object(preferences.json)) == preferences, "\(one.what)")
        }
    }

    @Test("knows every word a key may hold")
    func words() throws {
        for (key, words) in try #require(try CaseFile.settings.get().words) {
            for word in words {
                #expect(Preferences(reading: .object([key: .string(word)])).json[key] == .string(word), "\(key)")
            }
        }
        let known = try #require(try CaseFile.settings.get().words)
        #expect(known["theme"]?.count == ThemeSetting.allCases.count)
        #expect(known["editorCursorStyle"]?.count == EditorCursorStyle.allCases.count)
        #expect(known["commitGpgSign"]?.count == CommitGpgSign.allCases.count)
    }

    @Test("a value set is checked like one from a file, and the file keeps whole numbers whole")
    func setting() throws {
        var preferences = Preferences(reading: .object(["future": .number(1)]))
        preferences[Preferences.uiFontSize] = 40
        preferences[Preferences.editorFontFamily] = "Hack"
        preferences[Preferences.tabSize] = 3
        preferences[Preferences.theme] = .dark
        preferences[Preferences.terminalShell] = "/bin/zsh"
        #expect(preferences[Preferences.uiFontSize] == 16)
        #expect(preferences[Preferences.editorFontFamily] == "Hack, monospace")
        #expect(preferences[Preferences.tabSize] == 4)
        #expect(preferences[Preferences.terminalShell] == "/bin/zsh")
        #expect(preferences.changedKeys == ["uiFontSize", "editorFontFamily", "theme", "terminalShell"])
        let text = String(decoding: try CoreJSON.encode(preferences.json), as: UTF8.self)
        #expect(text.contains(#""uiFontSize":16,"#))
        #expect(text.contains(#""theme":"dark""#))
        #expect(text.contains(#""future":1,"#))
        #expect(text.contains(#""terminalLineHeight":1.2,"#))
    }

    @Test("keeps what a later part checks as it is in the file")
    func later() {
        let templates: JSONValue = .array([.string("fix: "), .null])
        let preferences = Preferences(reading: .object(["commitTemplates": templates]))
        #expect(preferences[Preferences.commitTemplates] == templates)
        #expect(preferences.json["commitTemplates"] == templates)
        #expect(preferences[Preferences.aiAgentCommands] == .object([:]))
    }

    @Test("caps the tool switches, and accepts only whole ports in the range")
    func tools() {
        let many = Dictionary(uniqueKeysWithValues: (0..<350).map { ("tool_\($0)", JSONValue.bool(false)) })
        #expect(SettingValues.toolStates(.object(many))?.count == 300)
        #expect(SettingValues.toolStates(.string("git_status")) == nil)
        #expect(SettingValues.port(.string(" 1024 ")) == 1024)
        #expect(SettingValues.port(.string("")) == nil)
        #expect(SettingValues.port(.string("abc")) == nil)
        #expect(SettingValues.port(.number(65535)) == 65535)
        #expect(SettingValues.port(.number(65536)) == nil)
    }

    @Test("names font weights like the fonts do, and rounds a half up like the web")
    func small() {
        #expect([100, 300, 400, 900, 350].map(FontFamilies.weightName) == ["Thin", "Light", "Regular", "Black", "350"])
        #expect([2.5, -2.5, 2.4].map { SettingValues.rounded($0) } == [3, -2, 2])
        #expect(SettingValues.rulerColumn(.number(0.3)) == nil)
        #expect(SettingValues.trimmed(" \u{FEFF}\n é b\t") == "é b")
    }
}

@Suite("Window state")
struct WindowStateTests {
    @Test("has every key of the current app with its default")
    func defaults() throws {
        let cases = try CaseFile.state.get()
        // The current app reads this one but never writes it.
        let auto = ["activeRepoAuto": JSONValue.bool(true)]
        #expect(WindowState().json == cases.defaults.merging(auto) { $1 })
        #expect(Set(cases.later) == WindowState.laterKeys)
        #expect(Set(cases.defaults.keys).isSubset(of: WindowState.keys))
    }

    @Test("reads a file as the current app does")
    func cases() throws {
        let cases = try CaseFile.state.get()
        #expect(cases.cases.count > 10)
        for one in cases.cases {
            let state = WindowState(reading: one.file)
            let known = state.json.filter { WindowState.keys.contains($0.key) && $0.key != "activeRepoAuto" }
            #expect(cases.changed(known) == one.reads, "\(one.what)")
            #expect(state.unknown == one.unknown ?? [:], "\(one.what)")
            #expect(WindowState(reading: .object(state.json)).json == state.json, "\(one.what)")
        }
    }

    @Test("notes whether a session was recorded, and keeps that the active repository stays")
    func session() {
        #expect(!WindowState().isSessionRecorded)
        #expect(WindowState(reading: .object(["lastSession": .array([])])).isSessionRecorded)
        #expect(WindowState().followsOpenTab)
        let stays = WindowState(reading: .object(["activeRepoAuto": .bool(false)]))
        #expect(!stays.followsOpenTab)
        #expect(stays.json["activeRepoAuto"] == .bool(false))
    }

    @Test("gives back what a later part checks, and the session of the core")
    func kept() {
        let messages: JSONValue = .object(["/w": .texts(["fix: a"])])
        let windows: JSONValue = .array([.object(["folders": .texts(["/a"])])])
        let state = WindowState(reading: .object(["commitMessages": messages, "windows": windows]))
        #expect(state.json["commitMessages"] == messages)
        #expect(state.json["windows"] == windows)
        #expect(state.unknown.keys.sorted() == ["windows"])
        #expect(WindowState().json["commitMessages"] == nil)
    }

    @Test("keeps the layout of each window apart, but not what all of them share")
    func ownKeys() {
        let written = Set(WindowState().json.keys)
        #expect(WindowState.ownKeys.subtracting(["windows"]).isSubset(of: written))
        #expect(WindowState.ownKeys.isDisjoint(with: ["recentFolders", "openTabs"]))
    }

    @Test("reopens the workspace file first, then the folders, and nothing after Close Folder")
    func sessionSteps() {
        var state = WindowState()
        state.recentFolders = ["/recent"]
        #expect(state.sessionSteps == [.folders(["/recent"])])
        state.isSessionRecorded = true
        #expect(state.sessionSteps.isEmpty)
        state.lastSession = ["/a", "/b"]
        #expect(state.sessionSteps == [.folders(["/a", "/b"])])
        state.lastSessionFile = "/w.nibtree-workspace"
        #expect(state.sessionSteps == [.workspaceFile("/w.nibtree-workspace"), .folders(["/a", "/b"])])
        #expect(WindowState().sessionSteps.isEmpty)
    }
}
