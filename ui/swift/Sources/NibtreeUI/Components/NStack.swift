import NibtreeTokens
import SwiftUI

public enum NStackDirection: String, CaseIterable, Sendable { case row, column }
/// Cross-axis alignment (ui/web also has `baseline`, which comes with the rows that need it).
public enum NStackAlign: String, CaseIterable, Sendable { case start, center, end, stretch }
public enum NStackJustify: String, CaseIterable, Sendable { case start, center, end, between }
public enum NStackSurface: String, CaseIterable, Sendable { case none, editor, panel, alt }
public enum NStackLine: String, CaseIterable, Sendable { case none, top, bottom }
public enum NStackScroll: String, CaseIterable, Sendable { case none, y, x, both }
/// At most as wide as a page of settings (600), which would read badly across a wide window.
public enum NStackMaxWidth: String, CaseIterable, Sendable { case none, page }
/// A set width, so that the columns of rows line up: 16, 40, 70, 80, 90, 120 or 140 points.
public enum NStackWidth: String, CaseIterable, Sendable {
    case auto, icon, xxsmall, xsmall, small, medium, large, xlarge

    var points: CGFloat? {
        switch self {
        case .auto: nil
        case .icon: GMCellWidth.icon
        case .xxsmall: GMCellWidth.xxsmall
        case .xsmall: GMCellWidth.xsmall
        case .small: GMCellWidth.small
        case .medium: GMCellWidth.medium
        case .large: GMCellWidth.large
        case .xlarge: GMCellWidth.xlarge
        }
    }
}

/// Lays out its children in a row or a column with a gap from the space tokens: the Swift side of ui/web `Stack`
/// (docs/components/Stack.md). The web-only props (`element`, `role`, `label`...) are left out; `shrink`,
/// `maxHeight`, `sticky` and `busy` follow with the screens that use them. The web's `height="window"` is
/// `windowHeight()`: the parity check must see every prop of `init` in a picture, and a scenario has no window.
///
/// With `wrap` a row goes on in more lines when it is short of room. `responsive` measures the stack, so that what is
/// inside can step aside with `hideAt` when it gets narrow, itself a stack too.
public struct NStack<Content: View>: View {
    public typealias Direction = NStackDirection
    public typealias Align = NStackAlign
    public typealias Justify = NStackJustify
    public typealias Surface = NStackSurface
    public typealias Line = NStackLine
    public typealias Scroll = NStackScroll
    public typealias MaxWidth = NStackMaxWidth
    public typealias Width = NStackWidth

    private let direction: Direction
    private let gap: NSpacing
    private let padding: NSpacing
    private let paddingX: NSpacing?
    private let paddingY: NSpacing?
    private let align: Align
    private let justify: Justify
    private let wrap: Bool
    private let grow: Bool
    private let scroll: Scroll
    private let maxWidth: MaxWidth
    private let width: Width
    private let surface: Surface
    private let line: Line
    private let responsive: Bool
    private let hideAt: NNarrowStep?
    private let content: Content
    private var fillsWindow = false
    private var controller: NStackControl?

    public init(
        direction: Direction = .column, gap: NSpacing = .md, padding: NSpacing = .none, paddingX: NSpacing? = nil,
        paddingY: NSpacing? = nil, align: Align = .stretch, justify: Justify = .start, wrap: Bool = false,
        grow: Bool = false, scroll: Scroll = .none, maxWidth: MaxWidth = .none, width: Width = .auto,
        surface: Surface = .none, line: Line = .none,
        responsive: Bool = false, hideAt: NNarrowStep? = nil, @ViewBuilder content: () -> Content
    ) {
        self.direction = direction
        self.gap = gap
        self.padding = padding
        self.paddingX = paddingX
        self.paddingY = paddingY
        self.align = align
        self.justify = justify
        self.wrap = wrap
        self.grow = grow
        self.scroll = scroll
        self.maxWidth = maxWidth
        self.width = width
        self.surface = surface
        self.line = line
        self.responsive = responsive
        self.hideAt = hideAt
        self.content = content()
    }

    /// A whole window's screen: as tall as the room it is in. What grows in it may be shorter than its content, which
    /// then scrolls or is cut.
    public func windowHeight() -> NStack {
        var stack = self
        stack.fillsWindow = true
        return stack
    }

    /// The stack with its scrolling in `control`, for one with `scroll`.
    public func control(_ control: NStackControl) -> NStack {
        var stack = self
        stack.controller = control
        return stack
    }

    /// The theme color behind it, or nil for none.
    var surfaceToken: GMColorToken? {
        switch surface {
        case .none: nil
        case .editor: .editorBg
        case .panel: .panel
        case .alt: .panelAlt
        }
    }

    public var body: some View {
        // One choice between a plain stack, as most are, and all the rest: SwiftUI pays for every nested one.
        if scroll == .none, surface == .none, line == .none, !wrap, !responsive, hideAt == nil {
            layout { content }.layoutValue(key: NStackGrows.self, value: grow)
        } else if let hideAt {
            NStepsAside(at: hideAt) { full }.layoutValue(key: NStackGrows.self, value: grow)
        } else {
            full.layoutValue(key: NStackGrows.self, value: grow)
                .layoutValue(key: NStackShrinks.self, value: grow && (scroll == .y || scroll == .both))
        }
    }

    private var layout: NStackLayout {
        NStackLayout(
            axis: direction == .row ? .horizontal : .vertical, spacing: gap.points, align: align, justify: justify,
            insets: insets, fills: grow, width: width.points, maxWidth: maxWidth == .page ? GMViewWidth.page : nil,
            boxed: fillsWindow, squeezes: fillsWindow)
    }

    @ViewBuilder
    private var full: some View {
        let chrome = NStackChrome(
            inner: inner, scroll: scroll, control: controller, fill: surfaceToken, line: line)
        if responsive {
            chrome.modifier(NMeasuresBar(padding: insets.leading + insets.trailing))
        } else {
            chrome
        }
    }

    /// A column with `wrap` has all the height it needs, so it never does.
    @ViewBuilder
    private var inner: some View {
        if wrap, direction == .row {
            NWrapLayout(spacing: gap.points, align: align, justify: justify, insets: insets) { content }
        } else {
            layout { content }
        }
    }

    /// Padding, plus the line's 1 point at its edge (it adds to the height, like a CSS border).
    private var insets: EdgeInsets {
        let horizontal = (paddingX ?? padding).points
        let vertical = (paddingY ?? padding).points
        return EdgeInsets(
            top: vertical + (line == .top ? 1 : 0), leading: horizontal,
            bottom: vertical + (line == .bottom ? 1 : 0), trailing: horizontal)
    }
}

/// A stack that scrolls, or has a surface or a line: one canvas behind the children draws both, and reads the theme
/// itself, so a stack does not depend on it.
private struct NStackChrome<Inner: View>: View {
    let inner: Inner
    let scroll: NStackScroll
    let control: NStackControl?
    let fill: GMColorToken?
    let line: NStackLine

    var body: some View {
        if fill == nil && line == .none {
            scrolled
        } else {
            scrolled
                .background {
                    Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                        MainActor.assumeIsolated {
                            let palette = context.environment.nibtreePalette
                            context.withCGContext { cg in
                                if let fill {
                                    cg.setFillColor(palette.cgColor(fill))
                                    cg.fill(CGRect(origin: .zero, size: size))
                                }
                                if line != .none {
                                    cg.setFillColor(palette.cgColor(.borderStrong))
                                    let top = line == .top ? 0 : size.height - 1
                                    cg.fill(CGRect(x: 0, y: top, width: size.width, height: 1))
                                }
                            }
                        }
                    }
                }
                .layoutValue(key: NEndLine.self, value: line == .bottom ? .added : .none)
        }
    }

    /// A scroll view only when the content does not fit, like `overflow: auto`: a region that fits draws as a plain
    /// stack, and a scroll view (an AppKit view) costs many times a stack.
    @ViewBuilder
    private var scrolled: some View {
        switch scroll {
        case .none: inner
        case .y: ViewThatFits(in: .vertical) { inner; scrolling }
        case .x: ViewThatFits(in: .horizontal) { inner; ScrollView(.horizontal) { inner } }
        case .both: ViewThatFits(in: [.horizontal, .vertical]) { inner; ScrollView([.horizontal, .vertical]) { inner } }
        }
    }

    @ViewBuilder
    private var scrolling: some View {
        if let control {
            ScrollViewReader { proxy in
                ScrollView(.vertical) { inner }
                    .onAppear { control.show = { childId in proxy.scrollTo(childId) } }
            }
        } else {
            ScrollView(.vertical) { inner }
        }
    }
}
