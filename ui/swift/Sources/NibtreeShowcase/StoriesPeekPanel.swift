import NibtreeUI
import SwiftUI

/// A change's peek in every tone, and one in a pane too narrow for its detail.
struct PeekPanelStory: View {
    private let patch = [
        "@@ -10,3 +10,4 @@ export class Cart {", "   add(item: Item): void {", "     this.items.push(item);",
        "+    Queue.dispatch(\"added\", item.id);", "   }",
    ].joined(separator: "\n")
    @State private var tone = NPeekPanelTone.added
    @State private var event = "Nothing yet"

    var body: some View {
        NStack(gap: .md) {
            NSegmented(
                options: [
                    NSegmentedOption(value: NPeekPanelTone.added, label: "Added"),
                    NSegmentedOption(value: NPeekPanelTone.modified, label: "Modified"),
                    NSegmentedOption(value: NPeekPanelTone.deleted, label: "Deleted"),
                    NSegmentedOption(value: NPeekPanelTone.neutral, label: "Neutral"),
                ], value: $tone, label: "Tone")
            NPeekPanel(
                label: "Change in cart.ts", title: "cart.ts", detail: "Working tree changes, 2 of 4 changes",
                tone: tone, height: .medium, onclose: { event = "Escape" }
            ) {
                NPatchView(patch: patch, label: "cart.ts")
            } actions: {
                NIconButton(icon: .plus, label: "Stage this change", size: .compact) { event = "Stage" }
                NIconButton(icon: .discard, label: "Revert this change", size: .compact) { event = "Revert" }
                NIconButton(icon: .arrowDown, label: "Next change", size: .compact) { event = "Next" }
                NIconButton(icon: .arrowUp, label: "Previous change", size: .compact) { event = "Previous" }
                NIconButton(icon: .x, label: "Close", size: .compact) { event = "Close" }
            }
            NText(event, tone: .dim)
            NPeekPanel(
                label: "Change in cart.ts", title: "cart.ts",
                detail: "Working tree changes against the staged version, 12 of 148 changes", height: .xsmall
            ) {
                NPatchView(patch: patch, label: "cart.ts")
            }
            .frame(width: 320)
        }
        .frame(width: 640)
    }
}
