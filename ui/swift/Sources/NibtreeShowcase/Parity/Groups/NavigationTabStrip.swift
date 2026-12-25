import NibtreeTokens
import NibtreeUI
import SwiftUI

extension NavigationNode {
    /// A TabStrip scenario's props, read in `NavigationNode`'s init. `closable` and `addable` stand for `onclose` and
    /// `onnew`, which JSON cannot hold.
    struct TabStripProps: Sendable {
        let tabs: [NEditorTabData]
        let active: String?
        let label: String
        let focused: Bool
        let layout: NEditorTabLayout
        let look: NEditorTabLookStyle
        let newLabel: String
        let closable: Bool
        let addable: Bool
        let trailing: [ResolvedNode]

        @MainActor @Erased
        var view: AnyView {
            if trailing.isEmpty {
                NTabStrip(
                    tabs: tabs, active: .constant(active), label: label, focused: focused, layout: layout, look: look,
                    newLabel: newLabel, onClose: closable ? { _ in } : nil, onNew: addable ? { _ in } : nil)
            } else {
                NTabStrip(
                    tabs: tabs, active: .constant(active), label: label, focused: focused, layout: layout, look: look,
                    newLabel: newLabel, onClose: closable ? { _ in } : nil, onNew: addable ? { _ in } : nil
                ) {
                    ScenarioChildren(nodes: trailing)
                }
            }
        }
    }

    /// An editor tab's data, the `tab` of an EditorTab or one of a TabStrip's `tabs`.
    static func tab(_ tab: [String: PropValue]) -> NEditorTabData {
        let flag = { (name: String) -> Bool in tab[name]?.flag ?? false }
        return NEditorTabData(
            id: tab["id"]?.text ?? "", label: tab["label"]?.text ?? "",
            icon: tab["icon"]?.text.flatMap(GMIconName.init),
            iconTone: tab["iconTone"]?.text.flatMap(NEditorTabIconTone.init), hint: tab["hint"]?.text,
            title: tab["title"]?.text, preview: flag("preview"), dirty: flag("dirty"), pinned: flag("pinned"),
            mono: flag("mono"), fixed: flag("fixed"))
    }
}
