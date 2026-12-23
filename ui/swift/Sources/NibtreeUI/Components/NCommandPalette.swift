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
/// arrows and Return are left to it. The web's `step()` and `highlighted()` are on `NCommandPaletteControl`
/// (`control(_:)`). `onpick` runs on a click or Return: read `NSEvent.modifierFlags` there to open to the side.
/// `onkeydown` runs before the palette's own keys; true keeps the key from the palette and the field, like the web's
/// `preventDefault`.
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
    @State private var ownQuery = ""
    @State private var highlight = NPaletteHighlight()
    @State private var watch = NCommandPaletteWatch()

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

    private var ownList: Bool { Results.self != EmptyView.self }
    private var text: String { query?.wrappedValue ?? ownQuery }
    private var current: NPaletteHighlight {
        highlight.updated(items: items, query: text, preferred: preferred)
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
        let now = current
        return GeometryReader { room in
            NCommandPaletteRoom(look: look) {
                Color.clear
                    .contentShape(Rectangle())
                    // A press, not a whole click, closes, as on the web.
                    .gesture(DragGesture(minimumDistance: 0).onChanged { _ in close() })
                    .accessibilityHidden(true)
                popup(look, now: now, room: room.size)
                    .background { NPopupBox(radius: look.radius) }
                    // Clicks on the popup's own background stay on it.
                    .contentShape(Rectangle())
                    .onTapGesture {}
                    .environment(\.nibtreeCurrentColor, .text)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(label)
            }
        }
        .zIndex(NCommandPaletteLook.layer)
        .onChange(of: now, initial: true) { _, next in highlight = next }
        .onAppear {
            watch.dismissed = false
            watch.start(in: NPopoverWatch.currentWindow)
            listen()
        }
        .onDisappear {
            watch.stop()
            if watch.dismissed {
                watch.keyboard.giveBackSoon()
            }
        }
    }

    private func close() {
        guard open.wrappedValue, !watch.dismissed else {
            return
        }
        watch.dismissed = true
        open.wrappedValue = false
        onclose?()
    }

    private func listen() {
        watch.onKey = { press($0) }
        guard let controller else {
            return
        }
        // Not `self`, which holds the control.
        let (items, query, preferred) = (items, text, preferred)
        let (highlight, keys) = ($highlight, watch)
        controller.move = { step in
            Self.move(highlight, by: step, items: items, query: query, preferred: preferred, watch: keys)
        }
        controller.read = {
            let index = highlight.wrappedValue.updated(items: items, query: query, preferred: preferred).index
            return items.indices.contains(index) ? items[index] : nil
        }
    }

    private static func move(
        _ highlight: Binding<NPaletteHighlight>, by step: Int, items: [NPaletteItem], query: String,
        preferred: String?, watch: NCommandPaletteWatch
    ) {
        watch.pointed = nil
        watch.resting = NSEvent.mouseLocation
        highlight.wrappedValue = highlight.wrappedValue
            .updated(items: items, query: query, preferred: preferred)
            .stepped(by: step, items: items)
    }

    private func press(_ event: NSEvent) -> Bool {
        if onkeydown?(event) ?? false {
            return true
        }
        let index = current.index
        guard let action = NCrumbKey(event)?.paletteAction(ownList: ownList, highlighted: index) else {
            return false
        }
        switch action {
        case .step(let step):
            Self.move($highlight, by: step, items: items, query: text, preferred: preferred, watch: watch)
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
            highlight = now.moved(to: index, items: items)
        }
    }

    private func popup(_ look: NCommandPaletteLook, now: NPaletteHighlight, room: CGSize) -> some View {
        let border = NCommandPaletteLook.border
        let column = NStackLayout(
            axis: .vertical, spacing: 0, align: .stretch, justify: .start,
            insets: EdgeInsets(top: border, leading: border, bottom: border, trailing: border))
        return column {
            NCommandPaletteBar(row: NCommandPaletteLook.headRow) { head() }
                .background { NCommandPaletteLine() }
            NCommandPaletteBar(row: NCommandPaletteLook.scopesRow) { scopes() }
                .background { NCommandPaletteLine() }
                .environment(\.nibtreeCurrentColor, .textDim)
            NCommandPaletteFieldRow(
                look: look, icon: fieldIcon, label: label, query: query ?? $ownQuery, list: field, watch: watch,
                start: fieldStart, end: fieldEnd
            )
            .background { NCommandPaletteLine() }
            .environment(\.nibtreeCurrentColor, .textDim)
            NCommandPaletteBar(row: look.replaceRow) { replace() }
                .background { NCommandPaletteLine() }
                .environment(\.nibtreeCurrentColor, .textDim)
            if ownList {
                NCommandPaletteLook.listColumn { results() }
            } else {
                NCommandPaletteList(
                    look: look, items: items, highlighted: now.index, room: room, watch: watch,
                    rounded: Footer.self == EmptyView.self, onPick: { onpick?($0) }, onPoint: { point(at: $0) },
                    end: rowEnd)
            }
            NCommandPaletteHints { footer() }
                .background { NCommandPaletteLine(atTop: true) }
                .environment(\.nibtreeCurrentColor, .textFaint)
        }
    }
}
