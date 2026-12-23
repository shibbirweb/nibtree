import NibtreeTokens
import SwiftUI

public enum NNotificationKind: String, CaseIterable, Sendable {
    case info, success, warning, error
}

public enum NNotificationVariant: String, CaseIterable, Sendable {
    case balloon, row
}

/// One notification: the kind's icon, a bold title, where it came from, the detail and an action link. The Swift side
/// of ui/web `Notification` (docs/components/Notification.md). A `balloon` floats as a toast with a border and a
/// shadow; a `row` sits flat in a notification list, lit under the pointer, with its time after the source and an
/// accent dot when `unread`. `ondismiss` adds a close button that shows under the pointer; `onhold` hears the pointer
/// come in and leave, so a toast can stay while it is read. A detail taller than the token scrolls. The icon, words
/// and dot are drawn in one canvas; the link, the close button and a scrolled detail are the only other views. Not
/// yet like the web: the title and detail cannot be selected, the icon's tooltip is left out (a tooltip costs as much
/// as the text), and `onhold` hears the pointer only, not the keyboard focus.
public struct NNotification: View {
    public typealias Kind = NNotificationKind
    public typealias Variant = NNotificationVariant

    private let kind: Kind
    private let title: String
    private let detail: String?
    private let source: String?
    private let time: Date?
    private let actionLabel: String?
    private let variant: Variant
    private let unread: Bool
    private let onaction: (() -> Void)?
    private let ondismiss: (() -> Void)?
    private let onhold: ((Bool) -> Void)?
    @State private var hovering = false

    public init(
        kind: Kind, title: String, detail: String? = nil, source: String? = nil, time: Date? = nil,
        actionLabel: String? = nil, variant: Variant = .balloon, unread: Bool = false, onaction: (() -> Void)? = nil,
        ondismiss: (() -> Void)? = nil, onhold: ((Bool) -> Void)? = nil
    ) {
        self.kind = kind
        self.title = title
        self.detail = detail
        self.source = source
        self.time = time
        self.actionLabel = actionLabel
        self.variant = variant
        self.unread = unread
        self.onaction = onaction
        self.ondismiss = ondismiss
        self.onhold = onhold
    }

    public var body: some View {
        // A row shows its time; reading the shared clock keeps it current, like the web's live Time.
        let ago = variant == .row ? time.map { NTimeText.text($0, now: NClock.shared.now, format: .ago) } : nil
        let look = NNotificationLook(
            kind: kind, title: title, detail: detail, source: source, time: ago, linked: actionLabel != nil,
            variant: variant, unread: unread, closes: ondismiss != nil)
        let frame = NNotificationFrame(look: look) {
            NNotificationFace(look: look, hovering: hovering)
                .accessibilityLabel(look.words)
                .accessibilityHidden(look.words.isEmpty)
            if let actionLabel {
                NLink(actionLabel) { onaction?() }
                    .layoutValue(key: NNotificationPart.self, value: .link)
            }
            if look.scrolls {
                NNotificationDetail(look: look)
                    .layoutValue(key: NNotificationPart.self, value: .detail)
            }
            // The close button's room is always kept; the button itself is made only while it shows.
            if let ondismiss, hovering {
                NIconButton(
                    icon: .x, label: "Close", iconSize: .compact, size: .micro, tone: .dim, action: ondismiss
                )
                .layoutValue(key: NNotificationPart.self, value: .close)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(kind.label): \(title)")
        // A pointer watch costs every copy, so only a notification that uses the pointer has one.
        if ondismiss != nil || onhold != nil || variant == .row {
            frame.onHover { inside in
                hovering = inside
                onhold?(inside)
            }
        } else {
            frame
        }
    }
}
