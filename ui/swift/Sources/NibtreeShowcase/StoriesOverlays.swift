import NibtreeUI
import SwiftUI

/// Stories of the overlays that float over a whole window.
extension Stories {
    static let overlays: [Story] = [
        Story("ToastHost", group: "Overlays") { ToastHostStory() },
        Story("WindowLayer", group: "Overlays") { WindowLayerStory() },
        Story("Popover", group: "Overlays") { PopoverStory() },
        Story("Menu", group: "Overlays") { MenuStory() },
        Story("MenuButton", group: "Overlays") { MenuButtonStory() },
        Story("ChoiceMenu", group: "Overlays") { ChoiceMenuStory() },
        Story("MenuBar", group: "Overlays") { MenuBarStory() },
        Story("CrumbPopup", group: "Overlays") { CrumbPopupStory() },
        Story("Dialog", group: "Overlays") { DialogStory() },
        Story("CommandPalette", group: "Overlays") { CommandPaletteStory() },
    ]
}

struct ToastHostStory: View {
    @State private var items = ToastHostStory.samples

    static let samples = [
        NToastItem(id: 1, kind: .success, title: "Pushed to origin/main", source: "kb_dashboard"),
        NToastItem(
            id: 2, kind: .error, title: "Push failed", detail: "! [rejected] main -> main (fetch first)"),
        NToastItem(id: 3, kind: .success, title: "Stashed changes", action: NToastAction(label: "Undo", run: {})),
    ]

    var body: some View {
        NStack(padding: .lg, align: .start) {
            NButton("Show again", size: .small) { items = ToastHostStory.samples }
        }
        .frame(width: 520, height: 320, alignment: .topLeading)
        .overlay {
            NToastHost(
                items: items, ondismiss: { dismiss($0) },
                onaction: { toastId in
                    let action = items.first { $0.id == toastId }?.action
                    dismiss(toastId)
                    action?.run()
                })
        }
    }

    private func dismiss(_ toastId: Int) {
        items.removeAll { $0.id == toastId }
    }
}

/// The merge tool over a small window. Pick a branch, open the layer and close it with its button or Escape: the list
/// has the keyboard again.
struct WindowLayerStory: View {
    @State private var open = false
    @State private var branch = 0

    private static let branches = ["main", "develop", "feature/tax-rules"]

    var body: some View {
        NStack(padding: .lg, align: .start) {
            NButton("Open the merge tool") { open = true }
            NListRegion(label: "Branches", onKeyDown: { move($0) }) {
                ForEach(Self.branches.indices, id: \.self) { index in
                    NRow(selected: index == branch, action: { branch = index }) { NText(Self.branches[index]) }
                }
            }
        }
        .frame(width: 520, height: 320, alignment: .topLeading)
        .overlay {
            if open {
                layer
            }
        }
    }

    private var layer: some View {
        NWindowLayer(label: "Merge src/app.ts") {
            NToolbar(variant: .tab, label: "Merge") {
                NIcon(.merge, size: .regular, tone: .dim)
                NText("Merge Revisions for", weight: .semibold)
                NText("src/app.ts", mono: true)
            } end: {
                NIconButton(icon: .x, label: "Close merge", iconSize: .regular) { open = false }
            }
            NStack(gap: .none, grow: true) {
                NEmptyState(title: "The merge view goes here.", titleTone: .dim)
            }
        }
        .onExitCommand { open = false }
    }

    private func move(_ press: KeyPress) -> KeyPress.Result {
        switch press.key {
        case .downArrow: branch = min(branch + 1, Self.branches.count - 1)
        case .upArrow: branch = max(branch - 1, 0)
        default: return .ignored
        }
        return .handled
    }
}
