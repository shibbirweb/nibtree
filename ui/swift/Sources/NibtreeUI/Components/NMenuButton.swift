import NibtreeTokens
import SwiftUI

/// A button that opens a menu under itself, like a "..." button: the Swift side of ui/web `MenuButton`
/// (docs/components/MenuButton.md). With `text` it is an `NButton`, otherwise an `NIconButton` whose tooltip and
/// VoiceOver name is `label`. The menu lines up with the button's left edge, or its right edge with `alignEnd`.
///
/// With views for its words it is a picker of an `NAppHeader`: a ghost button with a chevron and an optional count,
/// what the current app builds from `Button` and its context menu. `isOpen` lets the owner open and close the menu.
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
    private let count: Int?
    private let words: AnyView?
    private let openedByOwner: Binding<Bool>?
    @State private var openedHere = false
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
        count = nil
        words = nil
        openedByOwner = nil
    }

    /// A picker in a header, with any views in a row as its words. The truncated ones shorten when room is short.
    /// VoiceOver reads `label` instead of them.
    public init<Words: View>(
        items: [NMenuItem], label: String, icon: GMIconName, count: Int? = nil, disabled: Bool = false,
        isOpen: Binding<Bool>? = nil, @ViewBuilder words: () -> Words
    ) {
        self.items = items
        self.label = label
        self.icon = icon
        text = ""
        alignEnd = false
        self.disabled = disabled
        self.count = count
        self.words = AnyView(words())
        openedByOwner = isOpen
    }

    private var isOpen: Bool { openedByOwner?.wrappedValue ?? openedHere }

    private func setOpen(_ open: Bool) {
        if let openedByOwner {
            openedByOwner.wrappedValue = open
        } else {
            openedHere = open
        }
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
                            label: label, onclose: { _, _ in setOpen(false) })
                    }
                }
            }
    }

    @ViewBuilder
    private var button: some View {
        if let words {
            NButton(
                variant: .ghost, icon: icon, trailingIcon: .chevronDown, count: count, disabled: disabled,
                action: toggle
            ) {
                words
            }
            // The button itself only speaks words of its own.
            .accessibilityLabel(label)
        } else if text.isEmpty {
            NIconButton(icon: icon, label: label, active: isOpen, disabled: disabled, action: toggle)
        } else {
            NButton(text, icon: icon, disabled: disabled, action: toggle)
        }
    }

    private func toggle() {
        if !isOpen {
            byKeyboard = !NMenuWatch.isMouseClick
        }
        setOpen(!isOpen)
    }
}
