import AppKit
import NibtreeTokens
import SwiftUI

private struct KeyboardTurnKey: EnvironmentKey {
    static let defaultValue = 0
}

extension EnvironmentValues {
    /// Another number gives the tab strip below the keyboard, as when the app moves to an editor group without a text.
    public var nibtreeKeyboardTurn: Int {
        get { self[KeyboardTurnKey.self] }
        set { self[KeyboardTurnKey.self] = newValue }
    }
}

/// The strip's keyboard: one focus for all its tabs, as one for each would cost as much as the tabs do. It moves from
/// spot to spot by itself and gives the Tab key back at both ends.
struct NTabStripKeyboard: ViewModifier {
    let isUsable: Bool
    /// The focus came; `true` when it came from what follows the strip.
    let gained: (Bool) -> Void
    let pressed: (KeyPress) -> KeyPress.Result
    @FocusState private var focused: Bool
    @Environment(\.nibtreeKeyboardTurn) private var turn

    func body(content: Content) -> some View {
        content
            // Like a button's: the Tab key gives it the focus, a click does not.
            .focusable(isUsable, interactions: .activate)
            .focusEffectDisabled()
            .focused($focused)
            .onChange(of: focused) { _, isFocused in
                if isFocused {
                    gained(Self.isBackward(NSApplication.shared.currentEvent))
                }
            }
            .onChange(of: turn) {
                if isUsable {
                    focused = true
                }
            }
            .onKeyPress(phases: .down) { pressed($0) }
    }

    private static func isBackward(_ event: NSEvent?) -> Bool {
        guard let event, event.type == .keyDown else {
            return false
        }
        return event.keyCode == 48 && event.modifierFlags.contains(.shift)
    }
}

/// The line around the part that the keyboard is on.
enum NTabStripRing {
    @MainActor
    static func draw(around box: CGRect, palette: Palette, in cg: CGContext) {
        let width = GMTabStripTokens.indicator
        let radius = GMRadius.small
        let line = box.insetBy(dx: width / 2, dy: width / 2)
        cg.addPath(CGPath(roundedRect: line, cornerWidth: radius, cornerHeight: radius, transform: nil))
        cg.setStrokeColor(palette.cgColor(.accent))
        cg.setLineWidth(width)
        cg.strokePath()
    }
}

extension NEditorTabLook {
    /// The name's button in the canvas: the tab without its close button.
    func nameBox(in size: CGSize, reach: CGFloat) -> CGRect {
        let left = reach + outerLeft
        let right = size.width - reach - outerRight - (closable ? GMTabStripTokens.closeSize : 0)
        return CGRect(x: left, y: reach, width: max(0, right - left), height: size.height - 2 * reach - bottomLine)
    }
}

extension NTabStrip {
    func enter(backward: Bool) {
        go(to: nextSpot(after: nil, backward: backward))
    }

    private func nextSpot(after spot: NTabStripSpot?, backward: Bool) -> NTabStripSpot? {
        NTabStripSpot.next(after: spot, in: tabs.map(\.id), closes: onClose != nil, backward: backward)
    }

    private func go(to spot: NTabStripSpot?) {
        kept.spot = spot
        if let spot, core.reveal(spot.tabId) {
            scrolls += 1
        }
    }

    func press(_ press: KeyPress) -> KeyPress.Result {
        guard press.modifiers.isDisjoint(with: [.command, .control, .option]) else {
            return .ignored
        }
        switch press.key {
        // Shift+Tab types a character of its own.
        case .tab, KeyEquivalent("\u{19}"):
            let next = nextSpot(
                after: kept.spot, backward: press.key != .tab || press.modifiers.contains(.shift))
            go(to: next)
            return next == nil ? .ignored : .handled
        // Return, and Enter on the number pad.
        case .return, .space, KeyEquivalent("\u{3}"):
            return use(kept.spot) ? .handled : .ignored
        default:
            return .ignored
        }
    }

    /// Presses the button the keyboard is on; false when its tab is gone.
    private func use(_ spot: NTabStripSpot?) -> Bool {
        guard let spot, let tab = tabs.first(where: { $0.id == spot.tabId }) else {
            return false
        }
        switch spot.part {
        case .name: select(tab.id)
        case .close:
            if tab.pinned, let onUnpin {
                onUnpin(tab.id)
            } else {
                onClose?(tab.id)
            }
        }
        return true
    }
}
