import NibtreeTokens
import NibtreeUI
import SwiftUI

extension NavigationNode {
    /// A SessionTabs scenario's props, read in `NavigationNode`'s init. `closable` stands for `onclose`, which JSON
    /// cannot hold.
    struct SessionTabsProps: Sendable {
        let sessions: [NSession]
        let value: String?
        let label: String
        let closable: Bool

        @MainActor @Erased
        var view: AnyView {
            NSessionTabs(
                sessions: sessions, value: .constant(value), label: label, onClose: closable ? { _ in } : nil)
        }
    }

    /// One of a SessionTabs' `sessions`: `{ key, name, icon, tone?, title? }`.
    static func session(_ session: [String: PropValue]) -> NSession {
        NSession(
            key: session["key"]?.text ?? "", name: session["name"]?.text ?? "",
            icon: session["icon"]?.text.flatMap(GMIconName.init) ?? .play,
            tone: session["tone"]?.text.flatMap(NEditorTabIconTone.init), title: session["title"]?.text)
    }
}
