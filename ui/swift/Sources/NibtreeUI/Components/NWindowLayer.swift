import AppKit
import NibtreeTokens
import SwiftUI

/// A modal page over the whole window, such as the merge tool: no dimming and no frame, its content fills it as a
/// column (an `NToolbar` at the top, then a growing view): the Swift side of ui/web `WindowLayer`
/// (docs/components/WindowLayer.md). Put it in an overlay of the window's content while it is open, under the overlay
/// of an `NToastHost`: like the web's `position: fixed` layer it takes the whole room, and clicks stay on it.
///
/// It takes the keyboard when it opens and gives it back when it goes. The content handles Escape, since leaving may
/// need a question first: a close button in its toolbar, and `.onExitCommand` on the layer.
public struct NWindowLayer<Content: View>: View {
    private let label: String
    private let content: Content
    @State private var keyboard = NWindowLayerFocus()
    @FocusState private var focused: Bool

    public init(label: String, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    public var body: some View {
        let keyboard = keyboard
        let column = NStackLayout(axis: .vertical, spacing: 0, align: .stretch, justify: .start, fills: true)
        column { content }
            // Exactly the room on offer: content too tall for it goes off the bottom, not off both ends.
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
            .background {
                Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                    MainActor.assumeIsolated {
                        let palette = context.environment.nibtreePalette
                        context.withCGContext { cg in
                            cg.setFillColor(palette.cgColor(.panel))
                            cg.fill(CGRect(origin: .zero, size: size))
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
            .focusable(interactions: .edit)
            .focusEffectDisabled()
            .focused($focused)
            .onAppear {
                keyboard.remember(in: NSApp?.keyWindow)
                focused = true
            }
            .onDisappear { keyboard.giveBackSoon() }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isModal)
    }
}
