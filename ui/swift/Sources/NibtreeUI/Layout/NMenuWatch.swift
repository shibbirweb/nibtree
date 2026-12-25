import AppKit

/// What an open menu hears, like Menu.svelte's key and window listeners: it sees the app's events while the menu
/// shows. The keys work the menu without the keyboard's focus, as in a system menu, so the view that had it keeps it.
@MainActor
final class NMenuWatch: NSObject {
    /// Where the menu and its open submenus are, in their window's content from its top left.
    var panels: [[Int]: CGRect] = [:]
    /// Where the button that opened the menu is, if one did: a click on it is the button's, which closes the menu.
    var trigger = CGRect.null
    var onKey: ((NMenuKey) -> Void)?
    /// A press outside every open menu, or another window or app came to the front.
    var onLeave: (() -> Void)?
    private(set) weak var window: NSWindow?
    private var monitor: Any?

    var isRunning: Bool { monitor != nil }

    /// Whether the app is handling a mouse click now; a button pressed without one (VoiceOver) opens its menu on the
    /// first item, as the web does for a click whose `detail` is 0.
    static var isMouseClick: Bool {
        let type = NSApp?.currentEvent?.type
        return type == .leftMouseUp || type == .leftMouseDown
    }

    /// Without a window (a picture being drawn) there is nothing to watch.
    func start(in window: NSWindow?, onKey: @escaping (NMenuKey) -> Void, onLeave: @escaping () -> Void) {
        stop()
        guard let window else {
            return
        }
        self.window = window
        self.onKey = onKey
        self.onLeave = onLeave
        NotificationCenter.default.addObserver(
            self, selector: #selector(windowLeft), name: NSWindow.didResignKeyNotification, object: window)
        NOpenLayers.open(self, in: window)
        monitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown]
        ) { [weak self] event in
            guard let self else {
                return event
            }
            return self.passes(event) ? event : nil
        }
    }

    /// Brings the keyboard to a window behind, in which a right click opened the menu: its keys work the menu, and it
    /// closes when another window takes the keyboard. Later, as SwiftUI is still putting the menu into the window.
    func takeKeyboard() {
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                if let window = self.window, self.isRunning, window.isVisible, !window.isKeyWindow {
                    window.makeKey()
                }
            }
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        NOpenLayers.close(self)
        NotificationCenter.default.removeObserver(self)
        monitor = nil
        onKey = nil
        onLeave = nil
    }

    @objc private func windowLeft() {
        onLeave?()
    }

    /// Whether `event` goes on to the app, after the menu used it.
    func passes(_ event: NSEvent) -> Bool {
        guard let window, event.window === window else {
            return true
        }
        if event.type == .keyDown {
            return passesKey(event, in: window)
        }
        guard let spot = NPopoverWatch.spot(event.locationInWindow, in: window) else {
            return true
        }
        if panels.values.contains(where: { $0.contains(spot) }) {
            // A right click on the menu is not one on the views under it.
            return event.type == .leftMouseDown
        }
        if event.type == .leftMouseDown, trigger.contains(spot) {
            return true
        }
        onLeave?()
        return true
    }

    /// The menu's own keys stop here. So does any other key typed alone, or it would change the text being edited
    /// under the menu; the app's shortcuts go on.
    private func passesKey(_ event: NSEvent, in window: NSWindow) -> Bool {
        if (window.firstResponder as? NSTextView)?.hasMarkedText() ?? false {
            return true
        }
        if let key = NMenuKey(event) {
            onKey?(key)
            return false
        }
        return !event.modifierFlags.isDisjoint(with: [.command, .control])
    }
}

extension NMenuKey {
    /// Virtual key codes, the same on every keyboard layout.
    private static let codes: [UInt16: NMenuKey] = [
        126: .up, 125: .down, 123: .left, 124: .right, 115: .home, 119: .end, 53: .escape, 36: .enter, 76: .enter,
        49: .space,
    ]

    /// Nil for a key a menu does not use, such as a letter with Command.
    @MainActor
    init?(_ event: NSEvent) {
        if let key = Self.codes[event.keyCode] {
            self = key
            return
        }
        guard event.modifierFlags.isDisjoint(with: [.command, .control, .option]),
            let typed = event.characters, typed.count == 1, let letter = typed.first,
            letter.isLetter || letter.isNumber || letter.isPunctuation || letter.isSymbol
        else {
            return nil
        }
        self = .letter(letter)
    }
}
