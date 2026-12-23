import NibtreeUI
import SwiftUI

/// Stories of the overlays that float over a whole window.
extension Stories {
    static let overlays: [Story] = [
        Story("ToastHost", group: "Overlays") { ToastHostStory() }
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
