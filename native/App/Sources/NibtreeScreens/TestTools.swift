#if DEBUG
import AppKit
import NibtreeKit
import NibtreeUI

/// Tools to try the app with, as if someone typed and clicked in one of its windows. No released app has them. What
/// they make goes to this window alone, never to the system: a click once landed in the browser of whoever worked.
enum TestTools {
    static let all: [McpTool] = [
        windows,
        McpTool(
            "test_type", "Type Text", in: "App", .writes,
            "Types a text into whatever has the keyboard in the window. For tests of the app only.",
            McpSchema.object(["text": McpSchema.text("The text to type.", least: 1)], needs: ["text"])
        ) { window, arguments in
            let text = try arguments.neededText("text", most: 100_000)
            return try await act(in: window) { host in
                guard let input = host.firstResponder as? any NSTextInputClient else {
                    throw McpToolError("Nothing that takes a text has the keyboard: \(keyboard(of: host))")
                }
                input.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
            }
        },
        McpTool(
            "test_key", "Press Key", in: "App", .writes,
            "Presses a key in the window. For tests of the app only; run_menu_command does what the menu's keys do.",
            McpSchema.object(
                [
                    "key": McpSchema.text(
                        "A character, shift, or one of: \(special.keys.sorted().joined(separator: ", "))."),
                    "modifiers": McpSchema.text("Any of cmd, shift, alt and ctrl, with + between them."),
                    "then": McpSchema.text(
                        "Keys that follow at once, before the app does anything: names with spaces between them."),
                ], needs: ["key"])
        ) { window, arguments in
            let key = try arguments.neededText("key")
            let held = try modifiers(arguments.text("modifiers") ?? "")
            let next = (try arguments.text("then") ?? "").split(separator: " ").map(String.init)
            return try await act(in: window) { host in
                try press(key, held, in: host)
                for key in next {
                    try press(key, [], in: host)
                }
            }
        },
        McpTool(
            "test_click", "Click", in: "App", .writes,
            "Clicks at a point of the window, in points from its top left, or drags from it. For tests only.",
            McpSchema.object(
                [
                    "x": McpSchema.whole("From the left.", least: 0),
                    "y": McpSchema.whole("From the top.", least: 0),
                    "clicks": McpSchema.whole("2 for a double click. Defaults to 1.", least: 1, most: 3),
                    "button": McpSchema.word("Defaults to left.", of: ["left", "right"]),
                    "modifiers": McpSchema.text("Any of cmd, shift, alt and ctrl, with + between them."),
                    "toX": McpSchema.whole("Drags to this point before the button goes up.", least: 0),
                    "toY": McpSchema.whole("Its place from the top.", least: 0),
                    "after": McpSchema.text("A key with its modifiers, such as ctrl+-, pressed just before the click."),
                    "then": McpSchema.text("Keys that follow at once: names with spaces between them."),
                ], needs: ["x", "y"])
        ) { window, arguments in
            let x = try arguments.neededWhole("x", in: 0...100_000)
            let y = try arguments.neededWhole("y", in: 0...100_000)
            let clicks = try arguments.whole("clicks", in: 1...3) ?? 1
            let isRight = try arguments.word("button", of: ["left", "right"]) == "right"
            let held = try modifiers(arguments.text("modifiers") ?? "")
            let (toX, toY) = (try arguments.whole("toX", in: 0...100_000), try arguments.whole("toY", in: 0...100_000))
            let isDrag = toX != nil || toY != nil
            let press = Press(
                start: CGPoint(x: x, y: y), end: isDrag ? CGPoint(x: toX ?? x, y: toY ?? y) : nil, clicks: clicks,
                isRight: isRight, held: held)
            let first = try arguments.text("after")?.split(separator: "+").map(String.init) ?? []
            let next = (try arguments.text("then") ?? "").split(separator: " ").map(String.init)
            return try await act(in: window) { host in
                if let key = first.last {
                    try Self.press(key, try modifiers(first.dropLast().joined(separator: "+")), in: host)
                }
                try await click(press, in: host) {
                    for key in next {
                        try Self.press(key, [], in: host)
                    }
                }
            }
        },
    ]

    /// The window that is tried now.
    @MainActor static private(set) weak var clicked: MainWindow?
    /// The view that the last click was for.
    @MainActor static var hit = ""

    /// Does something and says what had the keyboard before and after.
    @MainActor
    private static func act(
        in window: McpWindow, _ work: @MainActor (MainWindow) async throws -> Void
    ) async throws -> JSONValue {
        guard let host = window.host as? MainWindow else {
            throw McpToolError("The window closed")
        }
        let before = keyboard(of: host)
        clicked = host
        hit = ""
        defer {
            // Behind all others it stays the window in front to itself, or its carets would not show in a picture.
            if !Presence.isInBackground {
                clicked = nil
            }
        }
        try await work(host)
        // What was put into the queue comes in the next turns.
        try await Task.sleep(for: .milliseconds(100))
        return .object([
            "keyboardBefore": .string(before), "keyboardAfter": .string(keyboard(of: host)), "hit": .string(hit),
        ])
    }

    @MainActor
    private static func keyboard(of window: MainWindow) -> String {
        guard let responder = window.firstResponder, responder !== window else {
            return "nothing"
        }
        let label = (responder as? NSView)?.accessibilityLabel() ?? ""
        return "\(type(of: responder))" + (label.isEmpty ? "" : " \"\(label)\"")
    }

    // MARK: Keys

    /// The number of a key and what it types.
    private static let special: [String: (code: UInt16, text: String)] = [
        "return": (36, "\r"), "tab": (48, "\t"), "space": (49, " "), "delete": (51, "\u{7F}"),
        "escape": (53, "\u{1B}"), "forwardDelete": (117, "\u{F728}"), "home": (115, "\u{F729}"),
        "end": (119, "\u{F72B}"), "pageUp": (116, "\u{F72C}"), "pageDown": (121, "\u{F72D}"),
        "left": (123, "\u{F702}"), "right": (124, "\u{F703}"), "down": (125, "\u{F701}"), "up": (126, "\u{F700}"),
    ]

    /// The characters of an American keyboard by the numbers of their keys.
    private static let codes: [Character: UInt16] = {
        let rows: [(first: UInt16, keys: String)] = [
            (0, "asdfhgzxcv"), (11, "bqweryt123465=97-80]ou[ip"), (37, "lj'k;\\,/nm."), (50, "`"),
        ]
        var codes: [Character: UInt16] = [:]
        for row in rows {
            for (index, key) in row.keys.enumerated() {
                codes[key] = row.first + UInt16(index)
            }
        }
        return codes
    }()

    private static func modifiers(_ text: String) throws -> NSEvent.ModifierFlags {
        let known: [String: NSEvent.ModifierFlags] = [
            "cmd": .command, "shift": .shift, "alt": .option, "ctrl": .control,
        ]
        var held: NSEvent.ModifierFlags = []
        for word in text.split(separator: "+") {
            guard let flag = known[String(word)] else {
                throw McpToolError("Unknown modifier \"\(word)\": use cmd, shift, alt and ctrl")
            }
            held.insert(flag)
        }
        return held
    }

    @MainActor
    private static func press(_ key: String, _ held: NSEvent.ModifierFlags, in window: MainWindow) throws {
        if key == "shift" {
            // One tap: macOS tells of it twice, with and without its flag.
            for flags in [held.union(.shift), held] {
                post(try event(.flagsChanged, "", 56, flags, in: window))
            }
            return
        }
        var held = held
        let (code, plain): (UInt16, String)
        if let named = special[key] {
            (code, plain) = (named.code, named.text)
            if code > 114 {
                held.insert(.function)
            }
        } else if let character = key.lowercased().first, key.count == 1, let known = codes[character] {
            (code, plain) = (known, String(character))
        } else {
            throw McpToolError("Unknown key \"\(key)\"")
        }
        let typed = held.contains(.shift) ? plain.uppercased() : plain
        send(try event(.keyDown, typed, code, held, in: window), to: window)
    }

    @MainActor
    private static func event(
        _ kind: NSEvent.EventType, _ typed: String, _ code: UInt16, _ held: NSEvent.ModifierFlags,
        in window: MainWindow
    ) throws -> NSEvent {
        guard
            let event = NSEvent.keyEvent(
                with: kind, location: .zero, modifierFlags: held, timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, characters: typed,
                charactersIgnoringModifiers: typed, isARepeat: false, keyCode: code)
        else {
            throw McpToolError("No event for key \(code)")
        }
        return event
    }

    /// Through the app's queue, where dialogs and menus hear a key first. What they leave comes to the menu bar, which
    /// calls `deliver`: macOS would drop it, as the window is not in front.
    @MainActor
    private static func send(_ event: NSEvent, to window: MainWindow) {
        keys = [(event.keyCode, window)]
        post(event)
    }

    @MainActor private static var isDelivering = false
    /// The key under way. One that a dialog took is never asked for.
    @MainActor private static var keys: [(code: UInt16, window: MainWindow)] = []
    private static let clipboard: [String: Selector] = [
        "c": #selector(NSText.copy(_:)), "x": #selector(NSText.cut(_:)), "v": #selector(NSText.paste(_:)),
    ]

    /// Gives a key of `test_key` to its window, as macOS does in front: the menu bar, then the views, then the text.
    @MainActor
    static func deliver(_ event: NSEvent) -> Bool {
        // Behind all others every key is one of these, also one that waited for a popup and came back.
        guard !isDelivering, let window = event.window as? MainWindow,
            Presence.isInBackground || keys.contains(where: { $0.code == event.keyCode && $0.window === window })
        else {
            return false
        }
        keys = []
        // The menu bar is asked below, and asks here again.
        isDelivering = true
        defer { isDelivering = false }
        let key = (code: event.keyCode, window: window)
        if window.isEarly(event) {
            return true
        }
        let responder = key.window.firstResponder
        if event.modifierFlags.contains(.command), NCodePane.isEditor(responder),
            let action = clipboard[event.charactersIgnoringModifiers ?? ""] {
            // The menu bar asks the window in front. Only editors have a clipboard of their own while the app is tried.
            return responder?.tryToPerform(action, with: nil) ?? false
        }
        guard isForMenu(event) else {
            key.window.sendEvent(event)
            return true
        }
        if NSApplication.shared.mainMenu?.performKeyEquivalent(with: event) != true,
            !key.window.performKeyEquivalent(with: event) {
            key.window.sendEvent(event)
        }
        return true
    }

    /// macOS offers the menu bar no plain letter. Its own items on fn+E and fn+F would take an "e" and an "f".
    private static func isForMenu(_ event: NSEvent) -> Bool {
        let isFunctionKey = event.charactersIgnoringModifiers?.unicodeScalars.first.map { scalar in
            (0xF700...0xF8FF).contains(scalar.value)
        }
        return !event.modifierFlags.isDisjoint(with: [.command, .control]) || isFunctionKey == true
    }

    @MainActor
    static func post(_ event: NSEvent) {
        NSApplication.shared.postEvent(event, atStart: false)
    }
}

extension MainWindow {
    /// macOS gives a view no click in a window behind others, where the app stays while it is tried.
    public override var isKeyWindow: Bool { super.isKeyWindow || TestTools.clicked === self }
}
#endif
