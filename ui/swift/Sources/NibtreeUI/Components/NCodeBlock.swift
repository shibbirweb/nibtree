import NibtreeTokens
import SwiftUI

/// How tall a block of code grows before it scrolls: 200, 360 or 520 points, or `none` for as tall as its text.
public enum NCodeHeight: String, CaseIterable, Sendable {
    case none, small, medium, large

    /// The height in points, nil for no limit.
    public var points: CGFloat? {
        switch self {
        case .none: nil
        case .small: GMCodeHeight.small
        case .medium: GMCodeHeight.medium
        case .large: GMCodeHeight.large
        }
    }
}

/// Plain monospace text without an editor, such as a command's output or an error's details: the Swift side of ui/web
/// `CodeBlock` (docs/components/CodeBlock.md). `output` and `preview` keep their lines whole and scroll sideways, the
/// others wrap; a `prompt` scrolls past its own height when `maxHeight` is `none`. One canvas draws it at rest. It
/// becomes selectable text once the pointer is over it, and a scroll view once its text does not fit, under macOS's own
/// scroll bars (the web's take room beside the text). Tabs are drawn, and copied, as spaces.
public struct NCodeBlock: View {
    public enum Variant: String, CaseIterable, Sendable {
        case output, command, detail, preview, prompt, value
    }

    private let look: NCodeBlockLook
    private let text: String
    private let label: String?
    @State private var scrolls = false
    @State private var live = false

    public init(text: String, variant: Variant = .output, maxHeight: NCodeHeight = .none, label: String? = nil) {
        look = NCodeBlockLook(text: text, variant: variant, maxHeight: maxHeight)
        self.text = text
        self.label = label
    }

    public var body: some View {
        let look = look
        NCodeBlockFrame(look: look, overflow: scrolls ? nil : NOptionListOverflow(scrolls: $scrolls)) {
            NCodeBlockFace(look: look, words: !scrolls && !live)
            if scrolls {
                ScrollView(look.axes) {
                    NCodeBlockPage(look: look, live: live)
                }
                .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
                .defaultScrollAnchor(.topLeading)
            } else if live {
                NCodeBlockPage(look: look, live: true)
            }
        }
        .onHover { inside in
            if inside {
                live = true
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label ?? "")
        .accessibilityValue(text)
    }
}
