import Testing

@testable import NibtreeKit

/// The macOS cases of `keybinding.test.ts` and of `formatKeys` in `help/shortcuts.test.ts`.
@Suite("Keys")
struct KeybindingTests {
    @Test("reads both notations")
    func reads() {
        #expect(Keybinding(keys: "CmdOrCtrl+Shift+P") == Keybinding(code: "KeyP", shift: true, command: true))
        #expect(Keybinding(keys: "Ctrl+`") == Keybinding(code: "Backquote", control: true))
        #expect(Keybinding(keys: "Cmd+Shift+]")?.code == "BracketRight")
        #expect(Keybinding(keys: "Alt+Z") == Keybinding(code: "KeyZ", option: true))
        #expect(Keybinding(keys: "CmdOrCtrl+-")?.code == "Minus")
        #expect(Keybinding(keys: "Ctrl+Shift+-") == Keybinding(code: "Minus", control: true, shift: true))
        #expect(Keybinding(keys: "CmdOrCtrl+=")?.code == "Equal")
        #expect(Keybinding(keys: "Mod-Shift-d") == Keybinding(code: "KeyD", shift: true, command: true))
        #expect(Keybinding(keys: "Ctrl-Meta-g") == Keybinding(code: "KeyG", control: true, command: true))
        #expect(Keybinding(keys: "Alt-ArrowUp")?.code == "ArrowUp")
        #expect(Keybinding(keys: "-")?.code == "Minus")
        #expect(Keybinding(keys: " f7 ")?.code == "F7")
        #expect(Keybinding(keys: "9")?.code == "Digit9")
        #expect(Keybinding(keys: "PageDown")?.code == "PageDown")
    }

    @Test(
        "refuses what is no key",
        arguments: ["", "CmdOrCtrl+Shift", "CmdOrCtrl+Hyper", "A+B", "F99", "F07", "é", "++"])
    func refuses(keys: String) {
        #expect(Keybinding(keys: keys) == nil)
    }

    @Test("writes keys that read the same", arguments: ["CmdOrCtrl+Shift+P", "Ctrl+`", "CmdOrCtrl+-", "Alt+Up", "F7"])
    func writes(keys: String) throws {
        let binding = try #require(Keybinding(keys: keys))
        #expect(binding.keys == keys)
        #expect(Keybinding(keys: "Shift+Cmd+Ctrl+p")?.keys == "CmdOrCtrl+Ctrl+Shift+P")
    }

    @Test("a letter counts by what it types, with Option and for other keys the place does")
    func matches() {
        let palette = Keybinding(code: "KeyP", command: true)
        // On a Dvorak keyboard "p" is where "R" is on a US one.
        #expect(PressedKey(typed: "p", Keybinding(code: "KeyR", command: true)).matches(palette))
        #expect(PressedKey(typed: "P", palette).matches(palette))
        #expect(!PressedKey(typed: "l", palette).matches(palette))
        #expect(!PressedKey(typed: "p", Keybinding(code: "KeyP", control: true)).matches(palette))
        #expect(!PressedKey(typed: "p", Keybinding(code: "KeyP", shift: true, command: true)).matches(palette))
        let wrap = Keybinding(code: "KeyZ", option: true)
        #expect(PressedKey(typed: "y", wrap).matches(wrap))
        let terminal = Keybinding(code: "Backquote", control: true, shift: true)
        #expect(PressedKey(typed: "~", terminal).matches(terminal))
    }

    @Test("a key that only changes others records nothing")
    func records() {
        #expect(PressedKey(typed: "", Keybinding(code: "ShiftLeft", shift: true)).recorded == nil)
        #expect(PressedKey(typed: "", Keybinding(code: "")).recorded == nil)
        #expect(PressedKey(typed: "k", Keybinding(code: "KeyK", command: true)).recorded?.keys == "CmdOrCtrl+K")
    }

    @Test("shows keys as macOS does, and in words")
    func texts() {
        let symbols = ["CmdOrCtrl+Shift+E", "Ctrl+`", "CmdOrCtrl+-", "Shift+CmdOrCtrl+Z", "Mod-Alt-/", "Alt+Up", "F7"]
        #expect(symbols.map(KeyText.symbols) == ["⇧⌘E", "⌃`", "⌘-", "⇧⌘Z", "⌥⌘/", "⌥↑", "F7"])
        let words = ["CmdOrCtrl+Shift+G", "CmdOrCtrl+Alt+B", "Cmd+Up", "CmdOrCtrl+,", "Mod-Enter", "Ctrl+`"]
        #expect(words.map(KeyText.words) == ["Shift+Cmd+G", "Option+Cmd+B", "Cmd+Up", "Cmd+,", "Cmd+Enter", "Ctrl+`"])
    }

    /// What a German and a French keyboard type in the places the menu uses.
    private let german = KeyboardLayout(["Minus": "ß", "BracketRight": "+", "KeyZ": "y", "Slash": "-", "Digit9": "9"])
    private let french = KeyboardLayout(["KeyA": "q", "KeyZ": "w", "Digit9": "ç", "Backquote": "`", "Slash": "="])

    @Test("a menu's key is the character that its place types on the layout, a letter stays itself")
    func menuKeys() throws {
        func character(_ keys: String, _ layout: KeyboardLayout) throws -> String {
            MenuKey(try #require(Keybinding(keys: keys)), on: layout).character
        }
        #expect(try character("Cmd+Shift+]", german) == "+")
        #expect(try character("CmdOrCtrl+-", german) == "ß")
        #expect(try character("CmdOrCtrl+Z", german) == "z")
        #expect(try character("Alt+Z", german) == "y")
        #expect(try character("CmdOrCtrl+A", french) == "a")
        #expect(try character("Cmd+Alt+A", french) == "q")
        #expect(try character("Cmd+9", french) == "ç")
        // A layout that says nothing about a key.
        #expect(try character("CmdOrCtrl+,", KeyboardLayout([:])) == ",")
        #expect(try character("Cmd+9", KeyboardLayout(["Digit9": ""])) == "9")
        #expect(try character("Cmd+Up", german) == "\u{F700}")
        #expect(try character("F7", german) == "\u{F70A}")
        #expect(try character("Shift+F10", german) == "\u{F70D}")
        #expect(try character("CmdOrCtrl+Enter", german) == "\r")
        #expect(try character("Delete", german) == "\u{F728}")
    }

    @Test("knows the places by the numbers of macOS")
    func keyCodes() {
        let places = [35, 50, 126, 98, 36, 30, 117].map { KeyCodes.code(of: $0) }
        #expect(places == ["KeyP", "Backquote", "ArrowUp", "F7", "Enter", "BracketRight", "Delete"])
        #expect(KeyCodes.code(of: 200).isEmpty)
        let layout = KeyboardLayout(typed: { $0 == 27 ? "ß" : nil })
        #expect(layout == KeyboardLayout(["Minus": "ß"]))
        // Every key a command has by default has a place.
        for command in CommandRegistry.commands {
            #expect(command.defaultKeys.map { Keybinding(keys: $0) != nil } ?? true, "\(command.id)")
        }
    }
}
