import NibtreeUI
import SwiftUI

/// The web story's branches, a list long enough to scroll, and one with nothing to pick.
struct PickListStory: View {
    private static let branches = [
        NPickItem(value: "new", label: "Create new branch...", pinned: true),
        NPickItem(value: "main", label: "main", description: "current", group: "Local"),
        NPickItem(value: "develop", label: "develop", group: "Local"),
        NPickItem(
            value: "old-work", label: "old-work", description: "in another worktree", group: "Local", disabled: true),
        NPickItem(value: "origin/main", label: "origin/main", group: "Remote"),
        NPickItem(value: "origin/develop", label: "origin/develop", group: "Remote"),
    ]
    private static let tags = (0..<60).map { index in
        NPickItem(value: "v1.\(index).0", label: "v1.\(index).0", group: index < 30 ? "Older tags" : "Newer tags")
    }

    @State private var picked = "nothing yet"
    @State private var query = ""

    var body: some View {
        NStack(gap: .md) {
            NPickList(
                items: Self.branches, label: "Checkout branch", placeholder: "Branch name",
                onPick: { picked = $0 }, onCancel: { picked = "canceled" })
            NText("Picked: \(picked)", tone: .dim)
            NText("60 tags: the list scrolls, and the arrows keep the highlight in view", variant: .sectionLabel)
            NPickList(
                items: Self.tags, label: "Checkout tag", emptyText: "No tag matches", query: $query,
                onPick: { picked = $0 })
            NText("Filter: \(query)", tone: .dim)
            NText("no items", variant: .sectionLabel)
            NPickList(items: [], label: "Remote", emptyText: "No remotes yet", onPick: { picked = $0 })
        }
        .frame(width: 420)
    }
}
