import AppKit
import NibtreeTokens
import SwiftUI

public enum NSplitButtonVariant: String, CaseIterable, Sendable {
    case `default`, primary
}

public enum NSplitButtonSize: String, CaseIterable, Sendable {
    case normal, small
}

/// A main action joined to a menu of related actions, like Commit with Commit and Push behind its arrow: the Swift
/// side of ui/web `SplitButton` (docs/components/SplitButton.md). `menuLabel` is the arrow's VoiceOver name and
/// `title` the main part's tooltip, such as why it is off. `actionDisabled` turns off only the main part: the arrow
/// still opens the menu.
///
/// The menu shows over the view with `.nibtreePopovers()`, which every window's content has once; without it the
/// arrow opens nothing.
public struct NSplitButton: View {
    private let text: String
    private let items: [NMenuItem]
    private let menuLabel: String
    private let look: NSplitButtonLook
    private let disabled: Bool
    private let actionDisabled: Bool
    private let title: String?
    private let action: () -> Void
    @State private var isOpen = false
    /// Opened without the mouse (VoiceOver), so the menu starts on its first item.
    @State private var byKeyboard = false
    @State private var watch = NMenuWatch()

    public init(
        _ text: String, items: [NMenuItem], menuLabel: String, variant: NSplitButtonVariant = .primary,
        size: NSplitButtonSize = .normal, icon: GMIconName? = nil, disabled: Bool = false,
        actionDisabled: Bool = false, title: String? = nil, action: @escaping () -> Void
    ) {
        self.text = text
        self.items = items
        self.menuLabel = menuLabel
        look = NSplitButtonLook(text: text, variant: variant, size: size, icon: icon)
        self.disabled = disabled
        self.actionDisabled = actionDisabled
        self.title = title
        self.action = action
    }

    public var body: some View {
        NSplitButtonFrame {
            main
            NButton(
                with: look.arrow, spinning: false, badge: nil, disabled: disabled, action: toggle, label: EmptyView()
            )
            .accessibilityLabel(menuLabel)
            if isOpen {
                NMenuMark(watch: watch) { arrow in
                    NMenu(
                        items: items, x: arrow.maxX, y: arrow.maxY + GMSpace.s1, alignEnd: true, keyboard: byKeyboard,
                        label: menuLabel, onclose: { _, _ in isOpen = false })
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text)
    }

    @ViewBuilder
    private var main: some View {
        let button = NButton(
            with: look.main, spinning: false, badge: nil, disabled: disabled || actionDisabled, action: action,
            label: EmptyView())
        if let title {
            button.modifier(NHoverHelp(text: title))
        } else {
            button
        }
    }

    private func toggle() {
        if !isOpen {
            let type = NSApp?.currentEvent?.type
            byKeyboard = type != .leftMouseUp && type != .leftMouseDown
        }
        isOpen.toggle()
    }
}
