import Foundation
import Testing

@testable import NibtreeKit

/// The cases of `src/lib/stores/configPatch.test.ts`. A patch has its changes sorted by key here.
@Suite("Settings patch")
struct ConfigPatchTests {
    private func file(_ json: String) throws -> ConfigFile {
        try CoreJSON.decode(ConfigFile.self, from: Data(json.utf8))
    }

    private func change(_ path: [String], _ value: JSONValue) -> ConfigPatchSet {
        ConfigPatchSet(path: path, value: value)
    }

    @Test("is empty when nothing changed")
    func same() throws {
        let one = try file(#"{"theme":"dark","openTabs":{"a":{"tabs":["x"]}}}"#)
        #expect(ConfigPatch.diff(from: one, to: one).isEmpty)
    }

    @Test("sets changed values, null included, and removes keys that went away")
    func values() throws {
        let patch = ConfigPatch.diff(
            from: try file(#"{"theme":"dark","terminalShell":"zsh","old":1,"keybindings":{"file.save":"Cmd+S"}}"#),
            to: try file(#"{"theme":"light","terminalShell":null,"keybindings":{"file.save":null}}"#))
        #expect(
            patch.set == [
                change(["keybindings", "file.save"], .null), change(["terminalShell"], .null),
                change(["theme"], .string("light")),
            ])
        #expect(patch.remove == [["old"]])
        // The core and the other windows get it as JSON.
        #expect(try CoreJSON.decode(ConfigPatch.self, from: CoreJSON.encode(patch)) == patch)
    }

    @Test("compares objects entry by entry and lists whole")
    func entries() throws {
        let patch = ConfigPatch.diff(
            from: try file(#"{"openTabs":{"a":{"tabs":["x"]},"b":{"tabs":["y"]}},"recentFolders":["/a","/b"]}"#),
            to: try file(#"{"openTabs":{"a":{"tabs":["x"]},"b":{"tabs":["y","z"]}},"recentFolders":["/b","/a"]}"#))
        #expect(
            patch.set == [
                change(["openTabs", "b", "tabs"], .texts(["y", "z"])), change(["recentFolders"], .texts(["/b", "/a"])),
            ])
        #expect(patch.remove.isEmpty)
    }

    @Test("replaces a value that changed between an object and something else")
    func kinds() throws {
        let object = try file(#"{"a":{"b":1}}"#)
        #expect(
            ConfigPatch.diff(from: object, to: ["a": .array([.number(1)])]).set
                == [change(["a"], .array([.number(1)]))])
        #expect(
            ConfigPatch.diff(from: ["a": .number(1)], to: object).set
                == [change(["a"], .object(["b": .number(1)]))])
    }

    @Test("gives the other file when it is applied")
    func applies() throws {
        let base = try file(#"{"theme":"dark","openTabs":{"a":{"tabs":["x"]}},"gone":true}"#)
        let next = try file(#"{"theme":"light","openTabs":{"a":{"tabs":["x"]},"b":{"tabs":[]}},"added":null}"#)
        #expect(ConfigPatch.diff(from: base, to: next).applied(to: base) == next)
    }

    @Test("makes objects along a path, and skips what is not there to remove")
    func paths() throws {
        let patch = ConfigPatch(set: [change(["x", "deep"], .number(1))], remove: [["missing", "key"], []])
        #expect(patch.applied(to: ["x": .number(3)]) == (try file(#"{"x":{"deep":1}}"#)))
        let whole = ConfigPatch(set: [change([], .object(["b": .number(2)]))])
        #expect(whole.applied(to: ["a": .number(1)]) == ["b": .number(2)])
    }

    @Test("another window's change goes under what this window has not written yet")
    func rebases() throws {
        let base = try file(#"{"theme":"dark","editorFontSize":13,"openTabs":{"mine":1}}"#)
        let local = try file(#"{"theme":"dark","editorFontSize":15,"openTabs":{"mine":2}}"#)
        let theirs = try file(#"{"theme":"light","editorFontSize":14,"openTabs":{"mine":1,"theirs":9}}"#)
        let result = ConfigPatch.diff(from: base, to: theirs).rebased(base: base, local: local)
        #expect(result.base == theirs)
        #expect(
            result.local == (try file(#"{"theme":"light","editorFontSize":15,"openTabs":{"mine":2,"theirs":9}}"#)))
        // What this window writes next is only its own change.
        #expect(
            ConfigPatch.diff(from: result.base, to: result.local).set
                == [change(["editorFontSize"], .number(15)), change(["openTabs", "mine"], .number(2))])
    }

    @Test("follows what the other window removed")
    func removals() {
        let file: ConfigFile = ["a": .number(1), "b": .number(2)]
        let result = ConfigPatch(remove: [["b"]]).rebased(base: file, local: file)
        #expect(result.local == ["a": .number(1)])
    }

    @Test("leaves out the changes under some keys")
    func without() {
        let patch = ConfigPatch(
            set: [change(["sidebarWidth"], .number(300)), change(["openTabs", "a"], .number(1))],
            remove: [["leftPanel"], ["recentFolders"]])
        let left = ConfigPatch(set: [change(["openTabs", "a"], .number(1))], remove: [["recentFolders"]])
        #expect(patch.without(["sidebarWidth", "leftPanel"]) == left)
    }
}
