import NibtreeTokens
import NibtreeUI
import SwiftUI

extension OverlaysNode {
    /// A CommandPalette scenario's props, read in `OverlaysNode`'s init.
    struct CommandPaletteProps: Sendable {
        let open: Bool
        let items: [NPaletteItem]
        let query: String
        let placeholder: String
        let status: String
        let statusTone: NCommandPaletteStatusTone
        let emptyText: String
        let fieldIcon: GMIconName
        let fieldSize: NCommandPaletteFieldSize
        let size: NCommandPaletteSize
        let label: String
        let preferred: String?
        let field: Bool
    }

    /// A CommandPalette scenario's slots; a slot it leaves out has no nodes. `rowEnd` is the same on every row.
    struct CommandPaletteSlots: Sendable {
        let rowEnd: [ResolvedNode]
        let head: [ResolvedNode]
        let scopes: [ResolvedNode]
        let fieldStart: [ResolvedNode]
        let fieldEnd: [ResolvedNode]
        let results: [ResolvedNode]
        let replace: [ResolvedNode]
        let footer: [ResolvedNode]

        init(_ node: ScenarioNode) {
            rowEnd = ResolvedNode.list(node.slots?["rowEnd"])
            head = ResolvedNode.list(node.slots?["head"])
            scopes = ResolvedNode.list(node.slots?["scopes"])
            fieldStart = ResolvedNode.list(node.slots?["fieldStart"])
            fieldEnd = ResolvedNode.list(node.slots?["fieldEnd"])
            results = ResolvedNode.list(node.slots?["results"])
            replace = ResolvedNode.list(node.slots?["replace"])
            footer = ResolvedNode.list(node.slots?["footer"])
        }
    }

    /// With results of its own a palette shows no items, so that is another call without the `results` view.
    @MainActor @ViewBuilder
    static func drawCommandPalette(_ props: CommandPaletteProps, slots: CommandPaletteSlots) -> some View {
        if slots.results.isEmpty {
            NCommandPalette(
                open: .constant(props.open), items: props.items, query: .constant(props.query),
                placeholder: props.placeholder, status: props.status, statusTone: props.statusTone,
                emptyText: props.emptyText, fieldIcon: props.fieldIcon, fieldSize: props.fieldSize, size: props.size,
                label: props.label, preferred: props.preferred, field: props.field ? NListField() : nil,
                rowEnd: { _ in slot(slots.rowEnd) }, head: { slot(slots.head) }, scopes: { slot(slots.scopes) },
                fieldStart: { slot(slots.fieldStart) }, fieldEnd: { slot(slots.fieldEnd) },
                replace: { slot(slots.replace) }, footer: { slot(slots.footer) })
        } else {
            NCommandPalette(
                open: .constant(props.open), items: props.items, query: .constant(props.query),
                placeholder: props.placeholder, status: props.status, statusTone: props.statusTone,
                emptyText: props.emptyText, fieldIcon: props.fieldIcon, fieldSize: props.fieldSize, size: props.size,
                label: props.label, preferred: props.preferred, field: props.field ? NListField() : nil,
                rowEnd: { _ in slot(slots.rowEnd) }, head: { slot(slots.head) }, scopes: { slot(slots.scopes) },
                fieldStart: { slot(slots.fieldStart) }, fieldEnd: { slot(slots.fieldEnd) },
                results: { slot(slots.results) }, replace: { slot(slots.replace) }, footer: { slot(slots.footer) })
        }
    }
}
