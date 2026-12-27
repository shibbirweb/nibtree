import AppKit
import NibtreeTokens
import SwiftUI

/// A floating list at the top of the window to find and run something (Go to File, Search Everywhere, commands): the
/// Swift side of ui/web `CommandPalette` (docs/components/CommandPalette.md). Put it in an overlay of the window's
/// content: like the web's `position: fixed` layer it takes the whole room. It shows while `open` is true.
///
/// The caller filters `items` by `query`. The field has the keyboard: the arrows, Ctrl+N and Ctrl+P and the Page keys
/// move the highlight, Return picks, Escape or a press outside closes and gives the keyboard back.
///
/// With `results` the caller draws its own list in place of `items`, such as an `NList` with the same `field`: the
/// arrows and Return go to it, also with Shift or Command. The web's `step()` and `highlighted()` are on
/// `NCommandPaletteControl` (`control(_:)`). `onpick` runs on a click or Return: read the event's keys there to open to
/// the side. `onkeydown` runs before the palette's own keys; true keeps the key from the palette and the field, like
/// the web's `preventDefault`. It also hears the keys of a field in `replace`, where the palette has none of its own.
public struct NCommandPalette<
    RowEnd: View, Head: View, Scopes: View, FieldStart: View, FieldEnd: View, Results: View, Replace: View,
    Footer: View
>: View {
    private let open: Binding<Bool>
    private let items: [NPaletteItem]
    private let query: Binding<String>?
    private let placeholder: String
    private let status: String
    private let statusTone: NCommandPaletteStatusTone
    private let emptyText: String
    private let fieldIcon: GMIconName
    private let fieldSize: NCommandPaletteFieldSize
    private let size: NCommandPaletteSize
    private let label: String
    private let preferred: String?
    private let field: NListField?
    private let onpick: ((NPaletteItem) -> Void)?
    private let onkeydown: ((NSEvent) -> Bool)?
    private let onclose: (() -> Void)?
    private let rowEnd: (NPaletteItem) -> RowEnd
    private let head: () -> Head
    private let scopes: () -> Scopes
    private let fieldStart: () -> FieldStart
    private let fieldEnd: () -> FieldEnd
    private let results: () -> Results
    private let replace: () -> Replace
    private let footer: () -> Footer
    private var controller: NCommandPaletteControl?
    private var selects = false
    /// What it keeps, in one state: SwiftUI pays for each one.
    private struct Kept {
        let watch: NCommandPaletteWatch
        var ownQuery: String = ""
        /// Counts what moved the highlight, which `watch` holds: remembering it for the items on show draws nothing.
        var moves: Int = 0
        /// The field is a text field, once the palette is on screen.
        var editing: Bool = false
        /// The rows did not fit once.
        var overflows: Bool = false
    }

    @State private var kept = Kept(watch: NCommandPaletteWatch())
    private var watch: NCommandPaletteWatch { kept.watch }
    private var ownQuery: String { get { kept.ownQuery } nonmutating set { kept.ownQuery = newValue } }
    private var moves: Int { get { kept.moves } nonmutating set { kept.moves = newValue } }
    private var editing: Bool { get { kept.editing } nonmutating set { kept.editing = newValue } }
    private var overflows: Bool { get { kept.overflows } nonmutating set { kept.overflows = newValue } }

    public init(
        open: Binding<Bool> = .constant(true), items: [NPaletteItem] = [], query: Binding<String>? = nil,
        placeholder: String = "Type to search", status: String = "", statusTone: NCommandPaletteStatusTone = .faint,
        emptyText: String = "Nothing found", fieldIcon: GMIconName = .search,
        fieldSize: NCommandPaletteFieldSize = .normal, size: NCommandPaletteSize = .normal, label: String,
        preferred: String? = nil, field: NListField? = nil, onpick: ((NPaletteItem) -> Void)? = nil,
        onkeydown: ((NSEvent) -> Bool)? = nil, onclose: (() -> Void)? = nil,
        @ViewBuilder rowEnd: @escaping (NPaletteItem) -> RowEnd = { _ in EmptyView() },
        @ViewBuilder head: @escaping () -> Head = { EmptyView() },
        @ViewBuilder scopes: @escaping () -> Scopes = { EmptyView() },
        @ViewBuilder fieldStart: @escaping () -> FieldStart = { EmptyView() },
        @ViewBuilder fieldEnd: @escaping () -> FieldEnd = { EmptyView() },
        @ViewBuilder results: @escaping () -> Results = { EmptyView() },
        @ViewBuilder replace: @escaping () -> Replace = { EmptyView() },
        @ViewBuilder footer: @escaping () -> Footer = { EmptyView() }
    ) {
        self.open = open
        self.items = items
        self.query = query
        self.placeholder = placeholder
        self.status = status
        self.statusTone = statusTone
        self.emptyText = emptyText
        self.fieldIcon = fieldIcon
        self.fieldSize = fieldSize
        self.size = size
        self.label = label
        self.preferred = preferred
        self.field = field
        self.onpick = onpick
        self.onkeydown = onkeydown
        self.onclose = onclose
        self.rowEnd = rowEnd
        self.head = head
        self.scopes = scopes
        self.fieldStart = fieldStart
        self.fieldEnd = fieldEnd
        self.results = results
        self.replace = replace
        self.footer = footer
    }

    /// The palette with its `step(by:)` and `highlighted()` in `control`.
    public func control(_ control: NCommandPaletteControl) -> Self {
        var palette = self
        palette.controller = control
        return palette
    }
    /// The palette opens with its text selected, so that typing replaces it (the web's `field.select()`).
    public func selectingQuery() -> Self {
        var palette = self
        palette.selects = true
        return palette
    }

    private var ownList: Bool { Results.self != EmptyView.self }
    private var text: String { query?.wrappedValue ?? ownQuery }
    private var current: NPaletteHighlight {
        watch.highlight.updated(items: items, query: text, preferred: preferred)
    }

    public var body: some View {
        if open.wrappedValue {
            layer(
                NCommandPaletteLook(
                    items: ownList ? [] : items, placeholder: placeholder, status: status, statusTone: statusTone,
                    emptyText: emptyText, fieldSize: fieldSize, size: size))
        }
    }

    private func layer(_ look: NCommandPaletteLook) -> some View {
        if watch.isRunning {
            // The items and callbacks of this update, not of the one the palette opened with.
            listen()
        }
        // Read, so a key or the pointer that moves the highlight draws the palette again.
        _ = moves
        let now = current
        watch.highlight = now
        return popup(look, highlighted: now.index)
            .environment(\.nibtreeCurrentColor, .text)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
            .zIndex(NCommandPaletteLook.layer)
            .onAppear {
                watch.dismissed = false
                watch.start(in: NPopoverWatch.currentWindow, selects: selects)
                listen()
                // After the first frame: a picture drawn at once (ImageRenderer cannot draw an AppKit field) keeps the
                // canvas's text.
                DispatchQueue.main.async { editing = true }
            }
            .onDisappear {
                watch.stop()
                editing = false
                overflows = false
                if watch.dismissed {
                    watch.keyboard.giveBackSoon()
                }
            }
    }

    private func close() {
        watch.dismiss(open, then: onclose)
    }

    private func listen() {
        watch.onKey = { press($0) }
        watch.onOtherKey = onkeydown
        guard let controller else {
            return
        }
        // Not `self`, which holds the control.
        let (items, query, preferred) = (items, text, preferred)
        let (moves, watch) = ($kept.moves, watch)
        controller.move = { step in
            Self.move(moves, by: step, items: items, query: query, preferred: preferred, watch: watch)
        }
        controller.editor = { [weak watch] in watch?.editor }
        controller.take = { [weak watch] in watch?.takeKeyboard?() }
        let (open, onclose) = (open, onclose)
        controller.end = { watch.dismiss(open, then: onclose) }
        controller.read = { [weak watch] in
            guard let watch else {
                return nil
            }
            let index = watch.highlight.updated(items: items, query: query, preferred: preferred).index
            return items.indices.contains(index) ? items[index] : nil
        }
    }

    private static func move(
        _ moves: Binding<Int>, by step: Int, items: [NPaletteItem], query: String,
        preferred: String?, watch: NCommandPaletteWatch
    ) {
        watch.pointed = nil
        watch.resting = NSEvent.mouseLocation
        watch.highlight = watch.highlight
            .updated(items: items, query: query, preferred: preferred)
            .stepped(by: step, items: items)
        moves.wrappedValue += 1
    }

    private func press(_ event: NSEvent) -> Bool {
        if onkeydown?(event) ?? false {
            return true
        }
        let key = NCrumbKey(event)
        if ownList, let input = key?.listInput(event.modifierFlags), field?.core?.fieldInput?(input) == true {
            return true
        }
        let index = current.index
        guard let action = key?.paletteAction(ownList: ownList, highlighted: index) else {
            return false
        }
        switch action {
        case .step(let step):
            Self.move($kept.moves, by: step, items: items, query: text, preferred: preferred, watch: watch)
        case .pick:
            onpick?(items[index])
        case .close:
            close()
        }
        return true
    }

    /// The pointer moved over an item.
    private func point(at index: Int) {
        guard !items[index].disabled, watch.resting != NSEvent.mouseLocation else {
            return
        }
        watch.resting = nil
        let now = current
        if index != now.index {
            watch.pointed = index
            watch.highlight = now.moved(to: index, items: items)
            moves += 1
        }
    }

    /// Everything in one layout and one canvas over the backdrop, with the caller's views and the rows on them.
    private func popup(_ look: NCommandPaletteLook, highlighted: Int) -> some View {
        let scrolls = !ownList && (overflows || look.alwaysScrolls)
        return NCommandPalettePopup(
            look: look, ownList: ownList, placed: watch.placed,
            overflow: scrolls || ownList ? nil : NOptionListOverflow(scrolls: $kept.overflows)
        ) {
            Color.clear
                .contentShape(Rectangle())
                // A press, not a whole click, closes, as on the web.
                .gesture(DragGesture(minimumDistance: 0).onChanged { _ in close() })
                .accessibilityHidden(true)
                .layoutValue(key: NCommandPalettePart.self, value: .backdrop)
            NCommandPaletteFace(
                look: look, icon: fieldIcon, query: editing && !text.isEmpty ? nil : text, placed: watch.placed,
                hasMessage: !ownList && look.lines.isEmpty
            )
            // Clicks on the popup's own background stay on it.
            .contentShape(Rectangle().inset(by: NPopupBox.reach))
            .onTapGesture {}
            head()
                .layoutValue(key: NCommandPalettePart.self, value: .head)
            scopes()
                .environment(\.nibtreeCurrentColor, .textDim)
                .layoutValue(key: NCommandPalettePart.self, value: .scopes)
            fieldStart()
                .environment(\.nibtreeCurrentColor, .textDim)
                .layoutValue(key: NCommandPalettePart.self, value: .start)
            if editing {
                NCommandPaletteInput(
                    look: look, label: label, query: query ?? $kept.ownQuery, list: field, watch: watch
                )
                .layoutValue(key: NCommandPalettePart.self, value: .query)
            }
            fieldEnd()
                .environment(\.nibtreeCurrentColor, .textDim)
                .layoutValue(key: NCommandPalettePart.self, value: .end)
            replace()
                .environment(\.nibtreeCurrentColor, .textDim)
                .layoutValue(key: NCommandPalettePart.self, value: .replace)
            if ownList {
                results()
                    .layoutValue(key: NCommandPalettePart.self, value: .results)
            } else {
                NCommandPaletteList(
                    look: look, items: items, highlighted: highlighted, scrolls: scrolls, watch: watch,
                    rounded: Footer.self == EmptyView.self, onPick: { onpick?($0) }, onPoint: { point(at: $0) },
                    end: rowEnd
                ).parts
            }
            footer()
                .environment(\.nibtreeCurrentColor, .textFaint)
                .layoutValue(key: NCommandPalettePart.self, value: .footer)
        }
    }
}
