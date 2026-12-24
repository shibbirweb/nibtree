import NibtreeTokens
import SwiftUI

/// The color of a peek panel's lines, like the change it shows.
public enum NPeekPanelTone: String, CaseIterable, Sendable {
    case added, modified, deleted, neutral

    var token: GMColorToken {
        switch self {
        case .added: .diffAddedEdge
        case .modified: .diffModifiedEdge
        case .deleted: .danger
        case .neutral: .borderStrong
        }
    }
}

/// A peek panel's whole height, from the view height tokens.
public enum NPeekPanelHeight: String, CaseIterable, Sendable {
    case xsmall, small, medium, large, xlarge

    /// Points: xsmall 120, small 160, medium 240, large 360, xlarge 468.
    public var points: CGFloat {
        switch self {
        case .xsmall: GMViewHeight.xsmall
        case .small: GMViewHeight.small
        case .medium: GMViewHeight.medium
        case .large: GMViewHeight.large
        case .xlarge: GMViewHeight.xlarge
        }
    }
}

/// A band set into an editor under a line, like VS Code's peek: the Swift side of ui/web `PeekPanel`
/// (docs/components/PeekPanel.md). A header with a title, a quieter detail and buttons at the end, the content below
/// at a set height, and a line above and below in the tone of what it shows.
///
/// Put `NIconButton`s with size `compact` in `actions`. The content is a column as wide as the panel; a view that
/// grows in a stack (`NPatchView`) fills the rest of the height. In a narrow panel the detail gives way first, ending
/// in an ellipsis. `onclose` is Escape while something inside the panel has the keyboard and does not use the key
/// itself. One canvas draws the band, its lines and the header's words.
public struct NPeekPanel<Content: View, Actions: View>: View {
    private let look: NPeekPanelLook
    private let label: String
    private let onclose: (() -> Void)?
    private let content: Content
    private let actions: Actions

    public init(
        label: String, title: String, detail: String? = nil, tone: NPeekPanelTone = .neutral,
        height: NPeekPanelHeight = .large, onclose: (() -> Void)? = nil, @ViewBuilder content: () -> Content,
        @ViewBuilder actions: () -> Actions
    ) {
        look = NPeekPanelLook(title: title, detail: detail, tone: tone, height: height)
        self.label = label
        self.onclose = onclose
        self.content = content()
        self.actions = actions()
    }

    public var body: some View {
        let look = look
        let column = NStackLayout(axis: .vertical, spacing: 0, align: .stretch, justify: .start, fills: true)
        NPeekPanelLayout(look: look) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    context.withCGContext { cg in
                        look.draw(size: size, palette: palette, scale: scale, in: cg)
                    }
                }
            }
            .accessibilityLabel(look.spoken)
            column { content }
            actions
        }
        // Not a key press handler: that would take Escape before a field inside the panel could use it.
        .onExitCommand(perform: onclose)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

extension NPeekPanel where Actions == EmptyView {
    /// A panel with no buttons in its header.
    public init(
        label: String, title: String, detail: String? = nil, tone: NPeekPanelTone = .neutral,
        height: NPeekPanelHeight = .large, onclose: (() -> Void)? = nil, @ViewBuilder content: () -> Content
    ) {
        self.init(
            label: label, title: title, detail: detail, tone: tone, height: height, onclose: onclose, content: content
        ) {
            EmptyView()
        }
    }
}
