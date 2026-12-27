#if DEBUG
import AppKit
import NibtreeKit

/// Tools to try the app with, as if someone typed and clicked in one of its windows. No released app has them. What
/// they make goes to this window alone, never to the system: a click once landed in the browser of whoever worked.
enum TestTools {
    static let all: [McpTool] = [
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
                    "key": McpSchema.text("A character, or one of: \(special.keys.sorted().joined(separator: ", "))."),
                    "modifiers": McpSchema.text("Any of cmd, shift, alt and ctrl, with + between them."),
                ], needs: ["key"])
        ) { window, arguments in
            let key = try arguments.neededText("key")
            let held = try modifiers(arguments.text("modifiers") ?? "")
            return try await act(in: window) { try press(key, held, in: $0) }
        },
        McpTool(
            "test_click", "Click", in: "App", .writes,
            "Clicks at a point of the window, in points from its top left. For tests of the app only.",
            McpSchema.object(
                [
                    "x": McpSchema.whole("From the left.", least: 0),
                    "y": McpSchema.whole("From the top.", least: 0),
                    "clicks": McpSchema.whole("2 for a double click. Defaults to 1.", least: 1, most: 3),
                    "button": McpSchema.word("Defaults to left.", of: ["left", "right"]),
                ], needs: ["x", "y"])
        ) { window, arguments in
            let x = try arguments.neededWhole("x", in: 0...100_000)
            let y = try arguments.neededWhole("y", in: 0...100_000)
            let clicks = try arguments.whole("clicks", in: 1...3) ?? 1
            let isRight = try arguments.word("button", of: ["left", "right"]) == "right"
            return try await act(in: window) { try await click(CGPoint(x: x, y: y), clicks, isRight: isRight, in: $0) }
        },
    ]

    /// The window that is tried now.
    @MainActor fileprivate static weak var clicked: MainWindow?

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
        defer { clicked = nil }
        try await work(host)
        // What was put into the queue comes in the next turns.
        try await Task.sleep(for: .milliseconds(100))
        return .object(["keyboardBefore": .string(before), "keyboardAfter": .string(keyboard(of: host))])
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
        for kind in [NSEvent.EventType.keyDown, .keyUp] {
            guard
                let event = NSEvent.keyEvent(
                    with: kind, location: .zero, modifierFlags: held, timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, characters: typed,
                    charactersIgnoringModifiers: typed, isARepeat: false, keyCode: code)
            else {
                throw McpToolError("No event for \"\(key)\"")
            }
            post(event)
        }
    }

    /// Into the app's queue and not into the window: dialogs and menus hear keys before a window gets them.
    @MainActor
    private static func post(_ event: NSEvent) {
        NSApplication.shared.postEvent(event, atStart: false)
    }

    // MARK: Clicks

    @MainActor
    private static func click(_ point: CGPoint, _ clicks: Int, isRight: Bool, in window: MainWindow) async throws {
        guard let content = window.contentView, content.bounds.contains(point) else {
            throw McpToolError("That point is not in the window")
        }
        let place = NSPoint(x: point.x, y: content.bounds.height - point.y)
        for count in 1...clicks {
            let events = (isRight ? [NSEvent.EventType.rightMouseDown, .rightMouseUp] : [.leftMouseDown, .leftMouseUp])
                .compactMap { kind in
                    NSEvent.mouseEvent(
                        with: kind, location: place, modifierFlags: [],
                        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                        context: nil, eventNumber: 0, clickCount: count, pressure: 0)
                }
            guard events.count == 2 else {
                throw McpToolError("No event for a click")
            }
            guard let hit = content.hitTest(content.superview?.convert(place, from: nil) ?? place) else {
                throw McpToolError("Nothing takes a click there")
            }
            events.forEach { post($0) }
            let isCovered = window.isDialogOpen || window.chrome.contextMenu != nil || window.openMenu != nil
            if hit is NSText || hit is NSControl, !isRight, !isCovered {
                // It takes no first click in a window behind others, so it gets this one itself. It follows the mouse
                // and takes the end from the queue.
                NSApplication.shared.discardEvents(matching: .leftMouseDown, before: nil)
                hit.mouseDown(with: events[0])
            }
            try await Task.sleep(for: .milliseconds(50))
        }
    }
}

extension MainWindow {
    /// macOS gives a view no click in a window behind others, where the app stays while it is tried.
    public override var isKeyWindow: Bool { super.isKeyWindow || TestTools.clicked === self }
}
#endif
