import NibtreeTokens
import SwiftUI

/// A patch in monospace with its lines colored: added and removed lines tinted, hunk headers in the accent color, file
/// headers bold. The Swift side of ui/web `PatchView` (docs/components/PatchView.md). Read-only and selectable; for a
/// real diff use DiffView. Give `patch` (git diff output) or `lines` already split. `note` adds a last hunk-styled
/// line, such as "the diff is cut short". It fills its stack and scrolls what does not fit, under macOS's own scroll
/// bars. One canvas draws it at rest. It becomes selectable text once the pointer is over it, 200 lines at a time.
/// Tabs are drawn, and copied, as spaces.
public struct NPatchView: View {
    private let look: NPatchViewLook
    private let label: String
    @State private var scrolls = false
    @State private var live = false

    public init(patch: String = "", lines: [NPatchLine]? = nil, note: String = "", label: String) {
        look = NPatchViewLook(lines: lines ?? NPatchLines.split(patch), note: note)
        self.label = label
    }

    public var body: some View {
        let look = look
        let paged = scrolls || live || look.rows.count > NPatchViewLook.chunk
        NPatchViewFrame(look: look, overflow: scrolls ? nil : NOptionListOverflow(scrolls: $scrolls)) {
            NPatchViewFace(look: look, words: !paged)
            if paged {
                NPatchViewPages(look: look, live: live, scrolls: scrolls)
            }
        }
        .onHover { inside in
            if inside {
                live = true
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(look.spoken)
        .layoutValue(key: NStackGrows.self, value: true)
        .layoutValue(key: NStackShrinks.self, value: true)
    }
}
