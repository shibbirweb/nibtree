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
            "Clicks at a point of the window, in points from its top left, or drags from it. For tests of the app only.",
            McpSchema.object(
                [
                    "x": McpSchema.whole("From the left.", least: 0),
                    "y": McpSchema.whole("From the top.", least: 0),
                    "clicks": McpSchema.whole("2 for a double click. Defaults to 1.", least: 1, most: 3),
                    "button": McpSchema.word("Defaults to left.", of: ["left", "right"]),
                    "modifiers": McpSchema.text("Any of cmd, shift, alt and ctrl, with + between them."),
                    "toX": McpSchema.whole("Drags to this point before the button goes up.", least: 0),
                    "toY": McpSchema.whole("Its place from the top.", least: 0),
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
            return try await act(in: window) { try await click(press, in: $0) }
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
        defer {
            // Behind all others it stays the window in front to itself, or its carets would not show in a picture.
            if !Presence.isInBackground {
                clicked = nil
            }
        }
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
        // The time tells it apart in the queue.
        for kind in [NSEvent.EventType.keyDown, .keyUp] {
            guard
                let event = NSEvent.keyEvent(
                    with: kind, location: .zero, modifierFlags: held, timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, characters: typed,
                    charactersIgnoringModifiers: typed, isARepeat: false, keyCode: code)
            else {
                throw McpToolError("No event for \"\(key)\"")
            }
            send(event, to: window)
        }
    }

    /// Through the app's queue, where dialogs and menus hear a key first. What they leave goes to the window from here:
    /// macOS would drop it, as the window is not in front.
    @MainActor
    private static func send(_ event: NSEvent, to window: MainWindow) {
        keys.append((event.timestamp, window))
        if monitor == nil {
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { event in
                nonisolated(unsafe) let event = event
                let isDone = MainActor.assumeIsolated { deliver(event) }
                return isDone ? nil : event
            }
        }
        post(event)
    }

    @MainActor private static var keys: [(time: TimeInterval, window: MainWindow)] = []
    @MainActor private static var monitor: Any?

    /// As the app does it: a key with Command or Control may be one of a view or the menu bar.
    @MainActor
    private static func deliver(_ event: NSEvent) -> Bool {
        guard let index = keys.firstIndex(where: { $0.time == event.timestamp }) else {
            return false
        }
        let window = keys.remove(at: index).window
        let isShortcut = event.type == .keyDown && !event.modifierFlags.isDisjoint(with: [.command, .control])
        if isShortcut, window.performKeyEquivalent(with: event)
            || NSApplication.shared.mainMenu?.performKeyEquivalent(with: event) == true {
            return true
        }
        window.sendEvent(event)
        return true
    }

    @MainActor
    private static func post(_ event: NSEvent) {
        NSApplication.shared.postEvent(event, atStart: false)
    }

    // MARK: Clicks

    /// A press of the mouse; `end` is where a drag goes.
    private struct Press: Sendable {
        let start: CGPoint
        let end: CGPoint?
        let clicks: Int
        let isRight: Bool
        let held: NSEvent.ModifierFlags

        /// Where the mouse is, step by step.
        var steps: [(kind: NSEvent.EventType, point: CGPoint)] {
            let (down, up): (NSEvent.EventType, NSEvent.EventType) =
                isRight ? (.rightMouseDown, .rightMouseUp) : (.leftMouseDown, .leftMouseUp)
            guard let end else {
                return [(down, start), (up, start)]
            }
            let moves = (1...4).map { step -> (kind: NSEvent.EventType, point: CGPoint) in
                let part = CGFloat(step) / 4
                let point = CGPoint(
                    x: start.x + (end.x - start.x) * part, y: start.y + (end.y - start.y) * part)
                return (isRight ? .rightMouseDragged : .leftMouseDragged, point)
            }
            return [(down, start)] + moves + [(up, end)]
        }
    }

    @MainActor
    private static func click(_ press: Press, in window: MainWindow) async throws {
        guard let content = window.contentView, content.bounds.contains(press.start) else {
            throw McpToolError("That point is not in the window")
        }
        let place = { (point: CGPoint) in NSPoint(x: point.x, y: content.bounds.height - point.y) }
        for count in 1...press.clicks {
            let steps = press.steps
            let events = steps.compactMap { step in
                NSEvent.mouseEvent(
                    with: step.kind, location: place(step.point), modifierFlags: press.held,
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: count, pressure: 0)
            }
            guard events.count == steps.count else {
                throw McpToolError("No event for a click")
            }
            let start = place(press.start)
            guard let hit = content.hitTest(content.superview?.convert(start, from: nil) ?? start) else {
                throw McpToolError("Nothing takes a click there")
            }
            events.forEach { post($0) }
            let isCovered = window.isDialogOpen || window.chrome.contextMenu != nil || window.openMenu != nil
            if hit is NSText || hit is NSControl, !press.isRight, !isCovered {
                // It takes no first click in a window behind others, so it gets this one itself. It follows the mouse
                // and takes the rest from the queue.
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
