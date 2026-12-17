import NibtreeUI
import SwiftUI

extension FeedbackNode {
    /// A Notification scenario's props, read in `FeedbackNode`'s `case "Notification":` (kept here, as that file is
    /// at the line limit).
    struct NotificationProps: Sendable {
        let kind: NNotification.Kind
        let title: String
        let detail: String?
        let source: String?
        let time: Date?
        let actionLabel: String?
        let variant: NNotification.Variant
        let unread: Bool
        /// JSON holds no functions: `closable` stands for an `ondismiss`, which keeps the close button's room.
        let closable: Bool

        @MainActor
        var view: NNotification {
            NNotification(
                kind: kind, title: title, detail: detail, source: source, time: time, actionLabel: actionLabel,
                variant: variant, unread: unread, onaction: actionLabel == nil ? nil : {},
                ondismiss: closable ? {} : nil)
        }
    }
}
