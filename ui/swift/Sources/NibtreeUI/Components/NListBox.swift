import NibtreeTokens
import SwiftUI

/// How tall a list box grows before it scrolls, from the view height tokens; `none` grows with its rows.
public enum NListBoxMaxHeight: String, CaseIterable, Sendable {
    case none, xsmall, small, medium, large, xlarge

    /// The most points it takes, its border included: xsmall 120, small 160, medium 240, large 360, xlarge 468.
    public var points: CGFloat? {
        switch self {
        case .none: nil
        case .xsmall: GMViewHeight.xsmall
        case .small: GMViewHeight.small
        case .medium: GMViewHeight.medium
        case .large: GMViewHeight.large
        case .xlarge: GMViewHeight.xlarge
        }
    }
}

/// The room a list box keeps before its rows arrive: `list` leaves space for a loading or empty state.
public enum NListBoxMinHeight: String, CaseIterable, Sendable {
    case none, list

    /// The least points it takes, its border included.
    public var points: CGFloat? {
        self == .list ? GMListBoxTokens.minHeight : nil
    }
}

/// A bordered box on the editor background that holds a list inside a dialog, such as a push's commits or the remotes:
/// the Swift side of ui/web `ListBox` (docs/components/ListBox.md). Its children stack with no gap, each as wide as the
/// box, cut at its rounded corners. Rows draw their own lines (`NRow(line: true)`, `NStack(line: .bottom)`) and the box
/// drops the last one's. A child that grows, such as an `NEmptyState`, fills the room `minHeight` keeps.
///
/// The rows are one layout, in a scroll view only once they do not fit (a scroll view is an AppKit view and costs many
/// times the rows); it stays one after that, and the rows start over at that moment.
public struct NListBox<Content: View>: View {
    private let label: String
    private let look: NListBoxLook
    private let content: Content
    @State private var scrolls = false

    public init(
        label: String, maxHeight: NListBoxMaxHeight = .none, minHeight: NListBoxMinHeight = .none,
        @ViewBuilder content: () -> Content
    ) {
        self.label = label
        look = NListBoxLook(most: maxHeight.points, least: minHeight.points)
        self.content = content()
    }

    public var body: some View {
        rows
            .clipShape(NListBoxInside())
            .background {
                Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                    MainActor.assumeIsolated {
                        let palette = context.environment.nibtreePalette
                        context.withCGContext { cg in
                            NOptionListLook.drawBox(
                                box: CGRect(origin: .zero, size: size), fill: .editorBg, focused: false,
                                palette: palette, in: cg)
                        }
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
    }

    @ViewBuilder
    private var rows: some View {
        if scrolls {
            NListBoxRows(look: look, part: .frame) {
                ScrollView(.vertical) {
                    NListBoxRows(look: look, part: .scrolled) { content }
                }
            }
        } else {
            NListBoxRows(look: look, part: .whole(NOptionListOverflow(scrolls: $scrolls))) { content }
        }
    }
}
