import Foundation
import Observation

/// The messages of a window behind its Notifications panel (`src/lib/notifications/notifications.svelte.ts`). Nothing
/// is saved: the list is empty at each start.
@MainActor
@Observable
public final class NotificationStore {
    public private(set) var list = NotificationList()
    /// Unread when the panel opened, or arrived while it is shown: the panel marks them with a dot.
    public private(set) var fresh: Set<Int> = []
    /// The panel is on the screen.
    public private(set) var isShown = false
    /// The setting, as the window last read it.
    public var doNotDisturb = false
    @ObservationIgnored private var lastId = 0
    @ObservationIgnored private let now: () -> Date

    public init(now: @escaping () -> Date = { Date() }) {
        self.now = now
    }

    /// Keeps a message; returns its id. `time` is when it came, now unless a picture says otherwise.
    @discardableResult
    public func record(
        _ kind: NotificationKind, _ title: String, detail: String? = nil, action: NotificationAction? = nil,
        source: String? = nil, time: Date? = nil
    ) -> Int {
        lastId += 1
        let now = self.now()
        list.add(
            NotificationEntry(
                id: lastId, kind: kind, title: title, detail: Self.words(detail), source: Self.words(source),
                // One that comes while the list is shown is seen at once.
                time: time ?? now, isRead: isShown, action: action),
            at: now)
        if isShown {
            fresh.insert(lastId)
        }
        return lastId
    }

    private static func words(_ text: String?) -> String? {
        let words = SettingValues.trimmed(text ?? "")
        return words.isEmpty ? nil : words
    }

    /// Whether a message of this kind shows as a toast now.
    public func popsUp(_ kind: NotificationKind) -> Bool {
        NotificationList.shouldPopUp(kind, doNotDisturb: doNotDisturb, isListShown: isShown)
    }

    public func offersAction(_ entry: NotificationEntry) -> Bool {
        entry.offersAction(at: now())
    }

    /// Does what a message's link says, once: later clicks, or the toast's, do nothing.
    public func runAction(_ notificationId: Int) {
        guard let entry = list.entries.first(where: { $0.id == notificationId }), offersAction(entry) else {
            return
        }
        list.takeAction(notificationId)?.run()
    }

    /// The panel came on the screen or went.
    public func setShown(_ isShown: Bool) {
        guard isShown != self.isShown else {
            return
        }
        self.isShown = isShown
        if isShown {
            fresh = Set(list.entries.filter { !$0.isRead }.map(\.id))
            list.markAllRead()
        } else {
            fresh = []
        }
    }

    public func remove(_ notificationId: Int) {
        list.remove(notificationId)
        fresh.remove(notificationId)
    }

    public func clear() {
        list = NotificationList()
        fresh = []
    }

    public var bellTitle: String {
        NotificationList.bellTitle(
            unread: list.unreadAlerts, total: list.entries.count, doNotDisturb: doNotDisturb)
    }
}
