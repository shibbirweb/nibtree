import NibtreeTokens
import SwiftUI

/// A button that opens a menu under itself, like a "..." button: the Swift side of ui/web `MenuButton`
/// (docs/components/MenuButton.md). With `text` it is an `NButton`, otherwise an `NIconButton` whose tooltip and
/// VoiceOver name is `label`. The menu lines up with the button's left edge, or its right edge with `alignEnd`.
///
/// The menu shows over the view with `.nibtreePopovers()`, which every window's content has once; without it the
/// button opens nothing.
public struct NMenuButton: View {
    private let items: [NMenuItem]
    private let label: String
    private let icon: GMIconName
    private let text: String
    private let alignEnd: Bool
    private let disabled: Bool
    @State private var isOpen = false
    /// Opened without the mouse (VoiceOver), so the menu starts on its first item.
    @State private var byKeyboard = false
    @State private var watch = NMenuWatch()

    public init(
        items: [NMenuItem], label: String, icon: GMIconName = .more, text: String = "", alignEnd: Bool = false,
        disabled: Bool = false
    ) {
        self.items = items
        self.label = label
        self.icon = icon
        self.text = text
        self.alignEnd = alignEnd
        self.disabled = disabled
    }

    public var body: some View {
        button
            .accessibilityValue(isOpen ? "expanded" : "collapsed")
            .overlay {
                if isOpen {
                    NMenuMark(watch: watch) { trigger in
                        let spot = NMenuPlace.point(below: trigger, alignEnd: alignEnd)
                        return NMenu(
                            items: items, x: spot.x, y: spot.y, alignEnd: alignEnd, keyboard: byKeyboard,
                            label: label, onclose: { _, _ in isOpen = false })
                    }
                }
            }
    }

    @ViewBuilder
    private var button: some View {
        if text.isEmpty {
            NIconButton(icon: icon, label: label, active: isOpen, disabled: disabled, action: toggle)
        } else {
            NButton(text, icon: icon, disabled: disabled, action: toggle)
        }
    }

    private func toggle() {
        if !isOpen {
            byKeyboard = !NMenuWatch.isMouseClick
        }
        isOpen.toggle()
    }
}
