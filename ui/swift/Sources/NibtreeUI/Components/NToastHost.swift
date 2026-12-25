import SwiftUI

/// The toasts as notification balloons in the bottom right corner, above the status bar and beside the right activity
/// bar, newest at the bottom: the Swift side of ui/web `ToastHost` (docs/components/ToastHost.md). It shows `items`,
/// oldest first; the caller's store decides when they go (`NToastItem.timeout`), and `onhold` tells it the pointer is
/// over one so it can stay. Put one per window in an overlay of the window's content: like the web's `position: fixed`
/// column it takes the whole room and draws only the toasts, so clicks beside them reach the content. `onaction` is
/// the store's to run the toast's link and close it. Not yet like the web: VoiceOver does not announce a new toast.
public struct NToastHost: View {
    private let items: [NToastItem]
    private let ondismiss: (Int) -> Void
    private let onaction: ((Int) -> Void)?
    private let onhold: ((Int, Bool) -> Void)?

    public init(
        items: [NToastItem], ondismiss: @escaping (Int) -> Void, onaction: ((Int) -> Void)? = nil,
        onhold: ((Int, Bool) -> Void)? = nil
    ) {
        self.items = items
        self.ondismiss = ondismiss
        self.onaction = onaction
        self.onhold = onhold
    }

    public var body: some View {
        NToastHostLayout {
            ForEach(items) { item in
                NNotification(
                    kind: item.kind, title: item.title, detail: item.detail, source: item.source,
                    actionLabel: item.action?.label, onaction: { onaction?(item.id) },
                    ondismiss: { ondismiss(item.id) }, onhold: { held in onhold?(item.id, held) })
            }
        }
    }
}
