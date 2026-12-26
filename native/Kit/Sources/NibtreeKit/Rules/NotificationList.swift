import Foundation

public enum NotificationKind: String, CaseIterable, Codable, Sendable {
    case info, success, warning, error
}

/// A message's link (Undo, Show...), kept with it while it is still useful.
public struct NotificationAction: Sendable {
    public let label: String
    public let run: @MainActor @Sendable () -> Void
    /// False once it cannot work any more, as what it acts on changed. A link with this check stays in the list for 30
    /// minutes, one without it for 2.
    public let isValid: (@MainActor @Sendable () -> Bool)?

    public init(
        label: String, isValid: (@MainActor @Sendable () -> Bool)? = nil,
        run: @escaping @MainActor @Sendable () -> Void
    ) {
        self.label = label
        self.isValid = isValid
        self.run = run
    }

    /// Links were made for a toast seen right away, so one that nobody checks lasts about as long as a toast plus a
    /// little.
    var lifetime: TimeInterval { isValid == nil ? 2 * 60 : 30 * 60 }
}

public struct NotificationEntry: Identifiable, Sendable {
    public let id: Int
    public let kind: NotificationKind
    public let title: String
    public let detail: String?
    /// Where it came from, such as the repository a push ran in.
    public let source: String?
    public let time: Date
    /// Seen in the list; only unread errors and warnings count on the bell.
    public internal(set) var isRead: Bool
    /// Nil once it ran, from the toast or from the list, or when it is too old.
    public internal(set) var action: NotificationAction?

    public init(
        id: Int, kind: NotificationKind, title: String, detail: String? = nil, source: String? = nil, time: Date,
        isRead: Bool = false, action: NotificationAction? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.detail = detail
        self.source = source
        self.time = time
        self.isRead = isRead
        self.action = action
    }

    private func isStale(at now: Date) -> Bool {
        action.map { now.timeIntervalSince(time) > $0.lifetime } ?? false
    }

    /// Whether the list still offers the link.
    @MainActor
    public func offersAction(at now: Date) -> Bool {
        guard let action, !isStale(at: now) else {
            return false
        }
        return action.isValid?() ?? true
    }

    fileprivate mutating func dropStaleAction(at now: Date) {
        if isStale(at: now) {
            action = nil
        }
    }
}

/// The messages of a window, newest first, and the rules around them (`src/lib/notifications/notificationModel.ts`).
public struct NotificationList: Sendable {
    public static let most = 200

    public private(set) var entries: [NotificationEntry] = []

    public init() {}

    /// Puts a message at the top. The oldest past the limit goes, and so do links that are too old, as they hold on to
    /// what they would undo.
    public mutating func add(_ entry: NotificationEntry, at now: Date) {
        dropStaleActions(at: now)
        entries.insert(entry, at: 0)
        entries.removeLast(max(0, entries.count - Self.most))
    }

    mutating func dropStaleActions(at now: Date) {
        for index in entries.indices {
            entries[index].dropStaleAction(at: now)
        }
    }

    public mutating func remove(_ notificationId: Int) {
        entries.removeAll { $0.id == notificationId }
    }

    public mutating func markAllRead() {
        for index in entries.indices {
            entries[index].isRead = true
        }
    }

    /// Takes a message's link out of the list, to run it once.
    public mutating func takeAction(_ notificationId: Int) -> NotificationAction? {
        guard let index = entries.firstIndex(where: { $0.id == notificationId }) else {
            return nil
        }
        defer { entries[index].action = nil }
        return entries[index].action
    }

    /// Unread errors and warnings: the bell's count.
    public var unreadAlerts: Int {
        entries.filter { !$0.isRead && ($0.kind == .error || $0.kind == .warning) }.count
    }

    /// An unread error turns the bell's count red; warnings alone keep it amber.
    public var hasUnreadError: Bool {
        entries.contains { !$0.isRead && $0.kind == .error }
    }

    /// Do Not Disturb keeps everything but errors off the screen. Nothing pops up while the list is shown, as a new
    /// message is there at once.
    public static func shouldPopUp(_ kind: NotificationKind, doNotDisturb: Bool, isListShown: Bool = false) -> Bool {
        !isListShown && (!doNotDisturb || kind == .error)
    }

    /// The bell's tooltip.
    public static func bellTitle(unread: Int, total: Int, doNotDisturb: Bool) -> String {
        let summary =
            if unread > 0 {
                "\(unread) unread \(unread == 1 ? "problem" : "problems")"
            } else if total > 0 {
                ChangeWords.count(total, "notification", "notifications")
            } else {
                "No notifications"
            }
        return doNotDisturb ? "\(summary). Do Not Disturb is on" : summary
    }
}
