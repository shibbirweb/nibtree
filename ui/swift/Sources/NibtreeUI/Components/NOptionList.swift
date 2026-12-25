import NibtreeTokens
import SwiftUI

/// One group of an `NOptionList`: its label, drawn in small capitals, and its options.
public struct NOptionGroup<Option> {
    public let label: String
    public let options: [Option]

    public init(label: String, options: [Option]) {
        self.label = label
        self.options = options
    }
}

extension NOptionGroup: Sendable where Option: Sendable {}

/// A bordered list to pick one option from, in groups, like Settings' color themes: the Swift side of ui/web
/// `OptionList` (docs/components/OptionList.md). `option` draws each option (a ThemeSwatch and a name) in a row with
/// the token gap; `optionKey` is an option's id and `value` the picked one's. A click picks; with the keyboard's
/// focus the arrows, Home, End and the page keys move the pick (`NOptionMove`), and the picked option stays in view.
/// While the options fit, one layout and one canvas draw the box, the group labels and the rows' backgrounds around
/// the options' views. The list becomes a scroll view only once they do not fit, like the web's `overflow-y: auto`
/// (a scroll view is an AppKit view and costs many times the rows); it stays one after that, and its rows start over
/// then. The keyboard's focus is read from the environment (`isFocused`), which costs no state.
public struct NOptionList<Option, Content: View>: View {
    @Binding private var value: String?
    private let label: String
    private let onPick: ((Option) -> Void)?
    private let option: (Option) -> Content
    private let flat: [Option]
    private let keys: [String]
    private let look: NOptionListLook
    @State private var hovered: Int?
    @State private var scrolls = false

    public init(
        groups: [NOptionGroup<Option>], optionKey: @escaping (Option) -> String, value: Binding<String?>,
        label: String, onPick: ((Option) -> Void)? = nil, @ViewBuilder option: @escaping (Option) -> Content
    ) {
        _value = value
        self.label = label
        self.onPick = onPick
        self.option = option
        flat = groups.flatMap(\.options)
        keys = flat.map(optionKey)
        look = NOptionListLook(labels: groups.map(\.label), counts: groups.map(\.options.count))
    }

    private var selected: Int? {
        value.flatMap { keys.firstIndex(of: $0) }
    }

    private func pick(_ index: Int?) {
        guard let index, flat.indices.contains(index) else {
            return
        }
        value = keys[index]
        onPick?(flat[index])
    }

    private func move(_ key: KeyEquivalent) {
        let step: NOptionMove.Key =
            switch key {
            case .upArrow: .up
            case .downArrow: .down
            case .home: .home
            case .end: .end
            case .pageUp: .pageUp
            default: .pageDown
            }
        pick(NOptionMove.next(from: selected ?? -1, key: step, count: flat.count))
    }

    public var body: some View {
        let selected = selected
        list(selected: selected)
            .focusable(!flat.isEmpty)
            .focusEffectDisabled()
            .onKeyPress(keys: [.upArrow, .downArrow, .home, .end, .pageUp, .pageDown]) { press in
                move(press.key)
                return .handled
            }
            .accessibilityRepresentation {
                VStack {
                    ForEach(keys.indices, id: \.self) { index in
                        Button(keys[index]) { pick(index) }
                            .accessibilityAddTraits(index == selected ? .isSelected : [])
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(label)
            }
    }

    /// The rows drawing the whole list while they fit; a box around a scroll view of them after that.
    @ViewBuilder
    private func list(selected: Int?) -> some View {
        if scrolls {
            NOptionListBox {
                ScrollViewReader { proxy in
                    ScrollView(.vertical) { rows(selected: selected, overflow: nil) }
                        .onAppear { reveal(selected, in: proxy) }
                        .onChange(of: selected) { _, now in reveal(now, in: proxy) }
                }
            }
        } else {
            rows(selected: selected, overflow: NOptionListOverflow(scrolls: $scrolls))
        }
    }

    /// The picked option scrolled into view, the least it takes (`scrollIntoView({ block: "nearest" })`).
    private func reveal(_ index: Int?, in proxy: ScrollViewProxy) {
        if let index {
            proxy.scrollTo(index)
        }
    }

    private func rows(selected: Int?, overflow: NOptionListOverflow?) -> some View {
        let (look, hot) = (look, hovered)
        let row = NStackLayout(
            axis: .horizontal, spacing: GMOptionListTokens.optionGap, align: .center, justify: .start,
            insets: NOptionListLook.optionInsets)
        return NOptionListRows(look: look, overflow: overflow) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    // The list's keyboard focus: `.list:focus` colors the pick and the box.
                    let focused = context.environment.isFocused
                    context.withCGContext { cg in
                        look.draw(
                            selected: selected, hovered: hot, focused: focused, size: size, palette: palette,
                            scale: scale, in: cg)
                    }
                }
            }
            ForEach(keys.indices, id: \.self) { index in
                row { option(flat[index]) }
            }
        }
        .onContinuousHover { phase in
            switch phase {
            case .active(let spot):
                hovered = look.placed.index(at: spot.y)
            case .ended:
                hovered = nil
            }
        }
        .onTapGesture(coordinateSpace: .local) { spot in pick(look.placed.index(at: spot.y)) }
    }
}
