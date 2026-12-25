/// The keys that send a command instead of a character, and the commands: xterm.js's `Keyboard.ts` on a Mac.
enum NTerminalKey: Equatable {
    case up, down, right, left, home, end, pageUp, pageDown, insert, delete, backspace, tab, enter, escape
    case function(Int)

    struct Modifiers: OptionSet {
        let rawValue: Int

        static let shift = Modifiers(rawValue: 1)
        static let option = Modifiers(rawValue: 2)
        static let control = Modifiers(rawValue: 4)
    }

    /// The key of an `NSEvent`'s `keyCode`.
    init?(code: UInt16) {
        let functions: [UInt16] = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]
        if let index = functions.firstIndex(of: code) {
            self = .function(index + 1)
            return
        }
        switch code {
        case 126: self = .up
        case 125: self = .down
        case 124: self = .right
        case 123: self = .left
        case 115: self = .home
        case 119: self = .end
        case 116: self = .pageUp
        case 121: self = .pageDown
        case 114: self = .insert
        case 117: self = .delete
        case 51: self = .backspace
        case 48: self = .tab
        case 36, 76: self = .enter
        case 53: self = .escape
        default: return nil
        }
    }

    func text(_ modifiers: Modifiers, applicationCursor: Bool) -> String {
        let escaped = modifiers.contains(.option) ? "\u{1B}" : ""
        switch self {
        case .up: return Self.letter("A", modifiers, applicationCursor)
        case .down: return Self.letter("B", modifiers, applicationCursor)
        case .right: return Self.letter("C", modifiers, applicationCursor)
        case .left: return Self.letter("D", modifiers, applicationCursor)
        case .home: return Self.letter("H", modifiers, applicationCursor)
        case .end: return Self.letter("F", modifiers, applicationCursor)
        case .pageUp: return Self.number(5, modifiers.contains(.control) ? modifiers : [])
        case .pageDown: return Self.number(6, modifiers.contains(.control) ? modifiers : [])
        case .insert: return Self.number(2, [])
        case .delete: return Self.number(3, modifiers)
        case .backspace: return escaped + (modifiers.contains(.control) ? "\u{08}" : "\u{7F}")
        case .tab: return modifiers.contains(.shift) ? "\u{1B}[Z" : "\t"
        case .enter: return escaped + "\r"
        case .escape: return escaped + "\u{1B}"
        case .function(let index):
            if index <= 4 {
                return Self.letter(["P", "Q", "R", "S"][index - 1], modifiers, true)
            }
            return Self.number([15, 17, 18, 19, 20, 21, 23, 24][index - 5], modifiers)
        }
    }

    private static func letter(_ letter: String, _ modifiers: Modifiers, _ isApplication: Bool) -> String {
        if !modifiers.isEmpty {
            return "\u{1B}[1;\(modifiers.rawValue + 1)\(letter)"
        }
        return (isApplication ? "\u{1B}O" : "\u{1B}[") + letter
    }

    private static func number(_ number: Int, _ modifiers: Modifiers) -> String {
        modifiers.isEmpty ? "\u{1B}[\(number)~" : "\u{1B}[\(number);\(modifiers.rawValue + 1)~"
    }

    /// What Control sends with a character key, or nil for nothing.
    static func control(_ key: String) -> String? {
        guard let code = key.lowercased().unicodeScalars.first?.value else {
            return nil
        }
        let sent: UInt32
        switch code {
        case 0x61...0x7A: sent = code - 0x60
        case 0x20, 0x40: sent = 0
        case 0x33...0x37: sent = code - 0x33 + 0x1B
        case 0x38: sent = 0x7F
        case 0x5B...0x5D: sent = code - 0x40
        case 0x5F: sent = 0x1F
        default: return nil
        }
        return Unicode.Scalar(sent).map { String(Character($0)) }
    }
}

/// What a program that listens to the pointer gets.
struct NTerminalPress {
    enum Kind {
        case down, up, drag, move, wheelUp, wheelDown
    }

    let kind: Kind
    /// 0 left, 1 middle, 2 right.
    let button: Int
    let modifiers: NTerminalKey.Modifiers
    /// Counted from 0.
    let column: Int
    let row: Int

    /// The report, or nil when the program does not listen to this.
    func text(_ modes: NTerminalCore.Modes) -> String? {
        guard isHeard(modes.mouse) else {
            return nil
        }
        var code: Int
        switch kind {
        case .down, .drag: code = button
        case .up: code = modes.mouseIsText ? button : 3
        case .move: code = 3
        case .wheelUp: code = 64
        case .wheelDown: code = 65
        }
        if kind == .drag || kind == .move {
            code += 32
        }
        if modes.mouse != .presses {
            code += modifiers.contains(.shift) ? 4 : 0
            code += modifiers.contains(.option) ? 8 : 0
            code += modifiers.contains(.control) ? 16 : 0
        }
        if modes.mouseIsText {
            return "\u{1B}[<\(code);\(column + 1);\(row + 1)\(kind == .up ? "m" : "M")"
        }
        let bytes = [code, column + 1, row + 1].compactMap { UInt8(exactly: $0 + 32) }.filter { $0 < 0x80 }
        return bytes.count == 3 ? "\u{1B}[M" + String(decoding: bytes, as: UTF8.self) : nil
    }

    private func isHeard(_ mouse: NTerminalCore.Mouse) -> Bool {
        switch mouse {
        case .none: false
        case .presses: kind == .down
        case .clicks: kind != .drag && kind != .move
        case .drags: kind != .move
        case .moves: true
        }
    }
}
