import NibtreeTokens
import SwiftUI

/// An app header's look: `flat` on the panel color over a line, or `rounded`, see-through on the window frame's color.
public enum NAppHeaderStyle: String, CaseIterable, Sendable {
    case flat, rounded
}

/// The bar across the top of the window: the Swift side of ui/web `AppHeader` (docs/components/AppHeader.md). The
/// navigation and the pickers are at the `start` (they shorten first in a narrow window), the busy words and the
/// actions at the `end`. Vertical `NDivider`s inside take the header's length and room.
///
/// `tint` is the project's glow from the top left corner, on the flat bar itself; with the rounded look the app shell
/// paints it. `windowControls` leaves room for the window's own buttons and lets the bar's empty space move the
/// window. `menuBar` is an `NMenuBar` (surface `.none`) in a row above, inside the same background and glow.
public struct NAppHeader<Menus: View, Start: View, End: View>: View {
    private let busy: String
    private let busyTitle: String?
    private let look: NAppHeaderLook
    private let menuBar: Menus
    private let start: Start
    private let end: End

    public init(
        busy: String = "", busyTitle: String? = nil, look: NAppHeaderStyle = .flat, tint: NProjectTint = .none,
        windowControls: Bool = false, @ViewBuilder menuBar: () -> Menus, @ViewBuilder start: () -> Start,
        @ViewBuilder end: () -> End
    ) {
        self.busy = busy
        self.busyTitle = busyTitle
        self.look = NAppHeaderLook(style: look, tint: tint, windowControls: windowControls)
        self.menuBar = menuBar()
        self.start = start()
        self.end = end()
    }

    public var body: some View {
        let gap = GMAppHeaderTokens.sideGap
        NAppHeaderFrame(look: look) {
            face
            if Menus.self != EmptyView.self {
                NStackLayout(axis: .vertical, spacing: 0, align: .stretch, justify: .start) { menuBar }
                    .layoutValue(key: NAppHeaderPart.self, value: .menu)
            }
            NShrinkRow(spacing: gap, wraps: true, keepsRoom: true) { start }
                .clipped()
                .layoutValue(key: NAppHeaderPart.self, value: .start)
            NShrinkRow(spacing: gap, wraps: true) {
                if !busy.isEmpty {
                    NAppHeaderBusy(words: busy, title: busyTitle ?? busy)
                }
                end
            }
            .layoutValue(key: NAppHeaderPart.self, value: .end)
        }
        .environment(\.nibtreeDividerMetrics, NDividerMetrics(length: GMAppHeaderTokens.dividerLength, space: gap))
        .layoutValue(key: NStackAlignSelf.self, value: .stretch)
        .accessibilityElement(children: .contain)
    }

    /// Behind everything, so only the bar's own empty space moves the window.
    @ViewBuilder
    private var face: some View {
        let look = look
        let canvas = Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                context.withCGContext { cg in
                    look.draw(size: size, palette: palette, in: cg)
                }
            }
        }
        if look.windowControls {
            canvas.modifier(NAppHeaderDrag())
        } else {
            canvas
        }
    }
}

extension NAppHeader where Menus == EmptyView {
    /// A header without a menu row, as on macOS.
    public init(
        busy: String = "", busyTitle: String? = nil, look: NAppHeaderStyle = .flat, tint: NProjectTint = .none,
        windowControls: Bool = false, @ViewBuilder start: () -> Start, @ViewBuilder end: () -> End
    ) {
        self.init(
            busy: busy, busyTitle: busyTitle, look: look, tint: tint, windowControls: windowControls,
            menuBar: { EmptyView() }, start: start, end: end)
    }
}

extension NAppHeader where End == EmptyView {
    /// A header without actions at its end.
    public init(
        busy: String = "", busyTitle: String? = nil, look: NAppHeaderStyle = .flat, tint: NProjectTint = .none,
        windowControls: Bool = false, @ViewBuilder menuBar: () -> Menus, @ViewBuilder start: () -> Start
    ) {
        self.init(
            busy: busy, busyTitle: busyTitle, look: look, tint: tint, windowControls: windowControls,
            menuBar: menuBar, start: start, end: { EmptyView() })
    }
}

extension NAppHeader where Menus == EmptyView, End == EmptyView {
    /// A header with its start side only.
    public init(
        busy: String = "", busyTitle: String? = nil, look: NAppHeaderStyle = .flat, tint: NProjectTint = .none,
        windowControls: Bool = false, @ViewBuilder start: () -> Start
    ) {
        self.init(
            busy: busy, busyTitle: busyTitle, look: look, tint: tint, windowControls: windowControls,
            menuBar: { EmptyView() }, start: start, end: { EmptyView() })
    }
}

/// What is running, after a spinner: cut at the token's width, and never narrower for want of room.
private struct NAppHeaderBusy: View {
    let words: String
    let title: String

    var body: some View {
        NShrinkRow(spacing: GMSpace.s3, maxWidth: GMAppHeaderTokens.busyMaxWidth) {
            NSpinner(label: words, size: .small)
            NText(words, variant: .small, tone: .dim, truncate: true)
        }
        .fixedSize(horizontal: true, vertical: false)
        .modifier(NHoverHelp(text: title))
        .padding(.trailing, GMSpace.s3)
    }
}
