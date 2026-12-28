import AppKit
import NibtreeKit

/// Back and Forward and the Navigation Bar of a window.
extension MainWindow {
    func connectNavigation() {
        bar.isCovered = { [weak self] in self.map { $0.isCovered || $0.popups.current != nil } ?? true }
        bar.search = { [weak self] in self?.popups.openSearch(.files, for: $0) }
        bar.tones = { [files] in files.changes }
        let keys = chrome.earlyKeys
        keys.waits = { [weak self] in
            guard let self else {
                return []
            }
            let list = bar.isOnItsWay || bar.isLoading ? EarlyWait.list(bar.reads) : nil
            let popup = popups.isOnItsWay ? EarlyWait.popup(popups.turn) : nil
            let step = navigation.isTraveling ? EarlyWait.step(navigation.stepTurn) : nil
            return [list, popup, step, texts.comingText.map { .text($0) }].compactMap { $0 }
        }
        keys.isLeft = { [weak self] wait in
            guard let self, case .step = wait else {
                return false
            }
            return navigation.isLeft
        }
        keys.hasCome = { [weak self] wait in
            guard let self else {
                return false
            }
            return switch wait {
            case .step: navigation.hasCome
            case .text: texts.hasKeyboardInShown
            case .list, .popup: bar.isOpen || popups.current != nil
            }
        }
        keys.deliver = { waited in waited.reversed().forEach { NSApplication.shared.postEvent($0, atStart: true) } }
    }

    /// Whether a key waits for a view that is on its way. Commands go on, but for those that act on a text.
    func isEarly(_ event: NSEvent) -> Bool {
        guard event.type == .keyDown, chrome.earlyKeys.isHolding,
            KeyRouter(settings.customKeys).isForText(PressedKey(event))
        else {
            return false
        }
        return chrome.earlyKeys.hold(event)
    }

    /// One step. Not under a dialog or a popup.
    func navigate(_ command: CommandId) {
        if !isDialogOpen {
            navigation.start(command)
        }
    }

    /// The two buttons at the side of a mouse, as in a browser.
    private static let sideButtons: [Int: CommandId] = [3: .navGoBack, 4: .navGoForward]

    private static let presses: Set<NSEvent.EventType> = [.leftMouseDown, .rightMouseDown, .otherMouseDown]

    public override func sendEvent(_ event: NSEvent) {
        if event.type == .otherMouseUp, let command = Self.sideButtons[event.buttonNumber] {
            navigate(command)
            return
        }
        if Self.presses.contains(event.type) {
            chrome.earlyKeys.leave()
        }
        if !isEarly(event) {
            super.sendEvent(event)
        }
    }

    /// Keys with Command come here first, such as Paste.
    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        isEarly(event) || super.performKeyEquivalent(with: event)
    }
}
