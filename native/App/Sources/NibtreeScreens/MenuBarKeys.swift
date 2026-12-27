import AppKit
import Carbon.HIToolbox
import NibtreeKit
import NibtreeUI

/// The menu bar's menu, which hears a key before AppKit looks for it among the items.
final class KeyedMenu: NSMenu {
    /// Nil lets AppKit go on.
    var onKey: ((NSEvent) -> Bool?)?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        #if DEBUG
        nonisolated(unsafe) let key = event
        if MainActor.assumeIsolated({ TestTools.deliver(key) }) {
            return true
        }
        #endif
        if let answer = onKey?(event) {
            return answer
        }
        return super.performKeyEquivalent(with: event)
    }
}

/// A view that uses some keys itself, such as an editor or the terminal: while it has the keyboard, the menu bar leaves
/// them to it.
@MainActor
public protocol KeyOwning: AnyObject {
    func ownsKey(_ press: PressedKey) -> Bool
}

extension KeyboardOwner {
    /// Who has the keyboard in a window, for this key. The view with the keyboard is asked, then the ones around it.
    @MainActor
    init(of press: PressedKey, in window: NSWindow?) {
        let first = window?.firstResponder
        if let text = first as? NSTextView, text.hasMarkedText() {
            // An input method is composing.
            self = .view
            return
        }
        var responder = first
        while let next = responder {
            if let owner = next as? any KeyOwning, owner.ownsKey(press) {
                self = .view
                return
            }
            responder = next.nextResponder
        }
        if NCodePane.isEditor(first) {
            self = .codeEditor
            return
        }
        let isTyping = (first as? NSText)?.isEditable ?? false
        self = isTyping ? .textField : .nobody
    }
}

extension PressedKey {
    @MainActor
    init(_ event: NSEvent) {
        let held = event.modifierFlags
        // With Command some layouts type other letters, Latin ones on a Cyrillic layout for example.
        let typed = event.characters(byApplyingModifiers: .command) ?? event.charactersIgnoringModifiers ?? ""
        self.init(
            typed: typed,
            Keybinding(
                code: KeyCodes.code(of: event.keyCode), control: held.contains(.control),
                option: held.contains(.option), shift: held.contains(.shift), command: held.contains(.command)))
    }
}

extension Keybinding {
    var modifiers: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if control {
            flags.insert(.control)
        }
        if option {
            flags.insert(.option)
        }
        if shift {
            flags.insert(.shift)
        }
        if command {
            flags.insert(.command)
        }
        return flags
    }
}

extension KeyboardLayout {
    /// The one in use. Where it does not say what its keys type (some input methods), a US keyboard.
    @MainActor
    static var current: KeyboardLayout {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
            let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else {
            return KeyboardLayout([:])
        }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        return KeyboardLayout(typed: { character(of: $0, in: data) })
    }

    /// What a key types alone. A dead key gives its accent.
    private static func character(of keyCode: UInt16, in layout: Data) -> String? {
        layout.withUnsafeBytes { bytes -> String? in
            guard let table = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else {
                return nil
            }
            var deadKeys: UInt32 = 0
            var length = 0
            var characters = [UniChar](repeating: 0, count: 4)
            let status = UCKeyTranslate(
                table, keyCode, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeys, characters.count, &length, &characters)
            return status == noErr && length > 0 ? String(utf16CodeUnits: characters, count: length) : nil
        }
    }
}

extension SystemItem {
    /// Without a target: whatever has the keyboard answers, then the window, then the app.
    @MainActor
    func makeItem(_ text: String?) -> NSMenuItem {
        let parts = self.parts
        let item = NSMenuItem(title: text ?? parts.text, action: parts.action, keyEquivalent: parts.key)
        item.keyEquivalentModifierMask = parts.held
        return item
    }

    private var parts: (text: String, action: Selector?, key: String, held: NSEvent.ModifierFlags) {
        switch self {
        case .cut: return ("Cut", #selector(NSText.cut(_:)), "x", .command)
        case .copy: return ("Copy", #selector(NSText.copy(_:)), "c", .command)
        case .paste: return ("Paste", #selector(NSText.paste(_:)), "v", .command)
        case .services: return ("Services", nil, "", [])
        case .hide: return ("Hide", #selector(NSApplication.hide(_:)), "h", .command)
        case .hideOthers:
            return ("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option])
        case .showAll: return ("Show All", #selector(NSApplication.unhideAllApplications(_:)), "", [])
        case .quit: return ("Quit", #selector(NSApplication.terminate(_:)), "q", .command)
        case .minimize: return ("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m", .command)
        case .zoom: return ("Zoom", #selector(NSWindow.performZoom(_:)), "", [])
        case .fullScreen:
            return ("Toggle Full Screen", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control])
        case .closeWindow: return ("Close Window", #selector(NSWindow.performClose(_:)), "w", .command)
        case .bringAllToFront:
            return ("Bring All to Front", #selector(NSApplication.arrangeInFront(_:)), "", [])
        }
    }
}
