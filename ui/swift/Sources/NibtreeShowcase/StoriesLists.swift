import NibtreeUI
import SwiftUI

/// Stories of the list components.
extension Stories {
    static let lists: [Story] = [
        Story("BulletList", group: "Feedback") {
            NStack(gap: .md) {
                NBulletList(items: ["editorFontSize", "theme"], label: "Changed settings") { key in
                    NText(key, mono: true)
                    NText(": changed")
                }
                NBulletList(
                    items: ["Fonts and sizes", "A longer fact that wraps beside its bullet and never under it"],
                    label: "Facts")
                NBulletList(items: [], label: "Nothing changed", emptyText: "Nothing yet")
            }
            .frame(width: 280)
        },
    ]
}
