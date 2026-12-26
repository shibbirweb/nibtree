import Foundation
import Testing

@testable import NibtreeKit

/// The cases of `src/lib/notifications/notificationModel.test.ts` about the list.
@MainActor
@Suite("Notification list")
struct NotificationModelTests {
    private let start = Date(timeIntervalSince1970: 1000)
    private let twoMinutes: TimeInterval = 2 * 60
    private let thirtyMinutes: TimeInterval = 30 * 60

    @MainActor
    private final class Flag {
        var isOn = true
    }

    private func entry(
        _ id: Int, _ kind: NotificationKind = .info, isRead: Bool = false, action: NotificationAction? = nil
    ) -> NotificationEntry {
        NotificationEntry(id: id, kind: kind, title: "m\(id)", time: start, isRead: isRead, action: action)
    }

    private func list(_ entries: NotificationEntry...) -> NotificationList {
        var list = NotificationList()
        for entry in entries.reversed() {
            list.add(entry, at: start)
        }
        return list
    }

    @Test("adds newest first and keeps at most 200")
    func most() {
        var list = NotificationList()
        for id in 1...NotificationList.most + 5 {
            list.add(entry(id), at: start)
        }
        #expect(list.entries.count == NotificationList.most)
        #expect(list.entries.first?.id == NotificationList.most + 5)
        #expect(list.entries.last?.id == 6)
    }

    @Test("counts unread errors and warnings only")
    func unread() {
        var list = list(
            entry(1, .error), entry(2, .warning), entry(3), entry(4, .success), entry(5, .error, isRead: true))
        #expect(list.unreadAlerts == 2)
        list.markAllRead()
        #expect(list.unreadAlerts == 0)
        #expect(list.entries.allSatisfy { $0.isRead })
    }

    @Test("offers a link without a check for 2 minutes, one with a check for 30")
    func lifetimes() {
        let plain = entry(1, .success, action: NotificationAction(label: "Undo") {})
        let checked = entry(2, .success, action: NotificationAction(label: "Open", isValid: { true }) {})
        #expect(plain.offersAction(at: start + twoMinutes))
        #expect(!plain.offersAction(at: start + twoMinutes + 1))
        #expect(checked.offersAction(at: start + twoMinutes + 1))
        #expect(!checked.offersAction(at: start + thirtyMinutes + 1))
        #expect(!entry(3).offersAction(at: start))
        var list = list(plain, checked)
        list.dropStaleActions(at: start + twoMinutes)
        #expect(list.entries.map { $0.action != nil } == [true, true])
        list.dropStaleActions(at: start + twoMinutes + 1)
        #expect(list.entries.map { $0.action != nil } == [false, true])
    }

    @Test("offers a link while it can work, and gives it once")
    func once() {
        let flag = Flag()
        let undo = NotificationAction(label: "Undo", isValid: { flag.isOn }) {}
        var list = list(entry(1, .success, action: undo))
        #expect(list.entries[0].offersAction(at: start))
        flag.isOn = false
        #expect(!list.entries[0].offersAction(at: start))
        #expect(list.takeAction(1)?.label == "Undo")
        #expect(list.takeAction(1) == nil)
        #expect(list.takeAction(9) == nil)
    }

    @Test("Do Not Disturb lets only errors pop up, and nothing does while the list is shown")
    func popUps() {
        for kind in NotificationKind.allCases {
            #expect(NotificationList.shouldPopUp(kind, doNotDisturb: false))
            #expect(NotificationList.shouldPopUp(kind, doNotDisturb: true) == (kind == .error))
            #expect(!NotificationList.shouldPopUp(kind, doNotDisturb: false, isListShown: true))
        }
    }

    @Test("removes one message and tells an unread error apart")
    func removes() {
        var list = list(entry(1, .error, isRead: true), entry(2, .warning), entry(3, .error))
        #expect(list.hasUnreadError)
        list.remove(3)
        #expect(list.entries.map(\.id) == [1, 2])
        #expect(!list.hasUnreadError)
    }

    @Test("words the bell's tooltip")
    func title() {
        let title = { (unread: Int, total: Int, isQuiet: Bool) in
            NotificationList.bellTitle(unread: unread, total: total, doNotDisturb: isQuiet)
        }
        #expect(title(0, 0, false) == "No notifications")
        #expect(title(1, 3, false) == "1 unread problem")
        #expect(title(0, 1, true) == "1 notification. Do Not Disturb is on")
    }
}
