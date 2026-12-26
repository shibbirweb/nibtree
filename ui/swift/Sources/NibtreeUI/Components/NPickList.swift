import AppKit
import NibtreeTokens
import SwiftUI

/// A filterable list to pick one item, like Checkout's branch list or the quick pick: the Swift side of ui/web
/// `PickList` (docs/components/PickList.md). Typing filters by words, the arrows move the highlight, Return picks and
/// Escape cancels, all from the filter. Groups get headings; pinned items always show. Without `query` the list keeps
/// the filter's text itself.
///
/// The rows are one canvas, and views in a scroll view only once they do not fit (a scroll view is an AppKit view and
/// costs many times the rows); it stays one after that. The highlight is worked out from the filter until a key or the
/// pointer moves it (`NPickMove`). A key's move also scrolls the row into view, which the web does not do.
public struct NPickList: View {
    private let items: [NPickItem]
    private let label: String
    private let placeholder: String
    private let emptyText: String
    private let query: Binding<String>?
    private let onPick: (String) -> Void
    private let onCancel: (() -> Void)?
    @State private var ownQuery = ""
    @State private var moved: NPickMove?
    @State private var scrolls = false

    public init(
        items: [NPickItem], label: String, placeholder: String = "Type to filter",
        emptyText: String = "Nothing matches", query: Binding<String>? = nil, onPick: @escaping (String) -> Void,
        onCancel: (() -> Void)? = nil
    ) {
        self.items = items
        self.label = label
        self.placeholder = placeholder
        self.emptyText = emptyText
        self.query = query
        self.onPick = onPick
        self.onCancel = onCancel
    }

    /// A row with an id that stays its own while the filter changes the rows around it.
    private struct Slot: Identifiable {
        let id: String
        let index: Int
        let row: NPickRow

        init(index: Int, row: NPickRow) {
            self.index = index
            self.row = row
            id =
                switch row {
                case .group: "group:\(index)"
                case .item(let item): "item:\(item.value)"
                }
        }
    }

    private var text: String { query?.wrappedValue ?? ownQuery }

    private func highlighted(in rows: [NPickRow]) -> Int {
        if let moved, moved.holds(items, query: text) {
            return moved.index
        }
        return NPickModel.initial(rows, query: text)
    }

    private func pick(_ row: NPickRow) {
        if let item = row.enabled {
            onPick(item.value)
        }
    }

    /// Whether the list used the filter's key.
    private func press(_ key: NInputKey) -> Bool {
        let rows = NPickModel.rows(items, query: text)
        let current = highlighted(in: rows)
        switch key {
        case .escape:
            guard let onCancel else {
                return false
            }
            onCancel()
        case .list(let input) where input.key == .step(.down) || input.key == .step(.up):
            let next = NPickModel.step(rows, from: current, direction: input.key == .step(.down) ? 1 : -1)
            moved = NPickMove(index: next, query: text, items: items, pointer: NSEvent.mouseLocation)
        case .list(let input) where input.key == .enter:
            if rows.indices.contains(current) {
                pick(rows[current])
            }
        case .list:
            return false
        }
        return true
    }

    /// The pointer moved over a row. Rows that scroll under a resting pointer after a key do not take the highlight.
    private func hover(_ index: Int) {
        if let resting = moved?.pointer, resting == NSEvent.mouseLocation {
            return
        }
        moved = NPickMove(index: index, query: text, items: items, pointer: nil)
    }

    public var body: some View {
        let slots = NPickModel.rows(items, query: text).enumerated().map { Slot(index: $0.offset, row: $0.element) }
        let highlighted = highlighted(in: slots.map(\.row))
        NStackLayout(axis: .vertical, spacing: NPickListLook.gap, align: .stretch, justify: .start) {
            NInput(value: query ?? $ownQuery, width: .fill, placeholder: placeholder, label: label)
                .keys { press($0) }
            list(slots, highlighted: highlighted)
                .accessibilityRepresentation { spoken(slots, highlighted: highlighted) }
        }
        // Typing the same words again starts from the first match, not from where the highlight was.
        .onChange(of: text) { moved = nil }
    }

    @ViewBuilder
    private func list(_ slots: [Slot], highlighted: Int) -> some View {
        if scrolls {
            ScrollViewReader { proxy in
                NPickListFrame {
                    ScrollView(.vertical) {
                        NPickListRows(overflow: nil) { rows(slots, highlighted: highlighted) }
                    }
                }
                .onChange(of: moved) { _, now in
                    if let now, now.pointer != nil, let slot = slots.first(where: { $0.index == now.index }) {
                        proxy.scrollTo(slot.id)
                    }
                }
            }
        } else {
            NPickListWhole(
                sheet: sheet(slots, highlighted: highlighted), overflow: NOptionListOverflow(scrolls: $scrolls),
                onHover: { index in
                    if index != highlighted, slots.indices.contains(index), slots[index].row.enabled != nil {
                        hover(index)
                    }
                },
                onPick: { index in
                    if slots.indices.contains(index) {
                        pick(slots[index].row)
                    }
                })
        }
    }

    private func sheet(_ slots: [Slot], highlighted: Int) -> NPickListSheet {
        guard !slots.isEmpty else {
            return NPickListSheet(lines: [.words(NPickListLook.empty(emptyText), NPickListLook.emptyInsets)])
        }
        return NPickListSheet(
            lines: slots.map { slot in
                switch slot.row {
                case .group(let name): .words(NPickListLook.heading(name), NPickListLook.headingInsets)
                case .item(let item):
                    .item(
                        NListRowLook(
                            label: item.label, description: item.description ?? "", icon: nil,
                            highlighted: slot.index == highlighted, disabled: item.disabled))
                }
            })
    }

    @ViewBuilder
    private func rows(_ slots: [Slot], highlighted: Int) -> some View {
        if slots.isEmpty {
            words(NPickListLook.empty(emptyText))
                .layoutValue(key: NPickListInsets.self, value: NPickListLook.emptyInsets)
        }
        ForEach(slots) { slot in
            switch slot.row {
            case .group(let name):
                words(NPickListLook.heading(name))
                    .layoutValue(key: NPickListInsets.self, value: NPickListLook.headingInsets)
            case .item(let item):
                NListRow(
                    label: item.label, description: item.description ?? "", highlighted: slot.index == highlighted,
                    disabled: item.disabled, action: { pick(slot.row) },
                    onHover: {
                        if slot.index != highlighted {
                            hover(slot.index)
                        }
                    })
            }
        }
    }

    /// Words in the list; an empty text takes no line, like an empty block.
    @ViewBuilder
    private func words(_ spec: NTextSpec) -> some View {
        if spec.text.isEmpty {
            Color.clear.frame(height: 0)
        } else {
            NTextCanvas(spec: spec)
        }
    }

    /// The list for VoiceOver, as its words are drawn.
    private func spoken(_ slots: [Slot], highlighted: Int) -> some View {
        VStack {
            if slots.isEmpty {
                Text(emptyText)
            }
            ForEach(slots) { slot in
                switch slot.row {
                case .group(let name):
                    Text(name)
                case .item(let item):
                    Button([item.label, item.description ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")) {
                        pick(slot.row)
                    }
                    .disabled(item.disabled)
                    .accessibilityAddTraits(slot.index == highlighted ? .isSelected : [])
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}
