import AppKit
import NibtreeKit

/// Back and Forward and the Navigation Bar of a window.
extension MainWindow {
    func connectNavigation() {
        bar.isCovered = { [weak self] in self.map { $0.isCovered || $0.popups.current != nil } ?? true }
        bar.search = { [weak self] in self?.popups.openSearch(.files, for: $0) }
        bar.tones = { [files] in files.changes }
        let keys = chrome.earlyKeys
        keys.reason = { [weak self] in
            guard let self else {
                return nil
            }
            if bar.isOnItsWay || bar.isLoading || popups.isOnItsWay {
                return .popup
            }
            return navigation.isTraveling ? .file : nil
        }
        keys.hasCome = { [weak self] reason in
            guard let self else {
                return false
            }
            return reason == .file || bar.isOpen || popups.current != nil
        }
        // A second step while one is under way does nothing.
        keys.isExempt = { [weak self] event in
            guard let self else {
                return true
            }
            let press = PressedKey(event)
            return [CommandId.navGoBack, .navGoForward].contains { $0.isPressed(press, self.settings.customKeys) }
        }
    }

    /// One step. Not under a dialog or a popup.
    func navigate(_ command: CommandId) {
        if !isDialogOpen {
            navigation.start(command)
        }
    }

    /// The two buttons at the side of a mouse, as in a browser.
    private static let sideButtons: [Int: CommandId] = [3: .navGoBack, 4: .navGoForward]

    public override func sendEvent(_ event: NSEvent) {
        if event.type == .otherMouseUp, let command = Self.sideButtons[event.buttonNumber] {
            navigate(command)
            return
        }
        if !chrome.earlyKeys.hold(event) {
            super.sendEvent(event)
        }
    }

    /// Keys with Command come here first, such as Paste.
    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        chrome.earlyKeys.hold(event) || super.performKeyEquivalent(with: event)
    }
}
