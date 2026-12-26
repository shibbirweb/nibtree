import Foundation
import Testing

@testable import NibtreeKit

/// The cases of `notificationModel.test.ts` about the history; the ones about toasts are in `WindowMessagesTests`.
@MainActor
@Suite("Notification store")
struct NotificationStoreTests {
    @MainActor
    private final class Clock {
        var now = Date(timeIntervalSince1970: 1000)
        var runs = 0
    }

    private let clock = Clock()

    private func makeStore() -> NotificationStore {
        NotificationStore(now: { [clock] in clock.now })
    }

    @Test("keeps every message, newest first, with its words cut clean")
    func records() {
        let store = makeStore()
        store.record(.success, "Saved a.txt", detail: " \n", source: "")
        store.record(.warning, "Careful", detail: "  detail  ", source: "web")
        #expect(store.list.entries.map(\.title) == ["Careful", "Saved a.txt"])
        #expect(store.list.entries.map(\.detail) == ["detail", nil])
        #expect(store.list.entries.map(\.source) == ["web", nil])
        #expect(store.list.unreadAlerts == 1)
        #expect(store.bellTitle == "1 unread problem")
    }

    @Test("Do Not Disturb keeps messages off the screen, not out of the list")
    func quiet() {
        let store = makeStore()
        store.doNotDisturb = true
        store.record(.info, "Fetched")
        #expect(!store.popsUp(.info))
        #expect(store.popsUp(.error))
        #expect(store.list.entries.count == 1)
    }

    @Test("marks what was unread when the list opened, until it closes")
    func fresh() {
        let store = makeStore()
        let first = store.record(.info, "Fetched")
        let second = store.record(.warning, "Behind")
        store.setShown(true)
        #expect(store.fresh == [first, second])
        #expect(store.list.unreadAlerts == 0)
        store.setShown(true)
        #expect(store.fresh == [first, second])
        store.setShown(false)
        #expect(store.fresh.isEmpty)
        store.setShown(true)
        #expect(store.fresh.isEmpty)
    }

    @Test("a message that comes while the list is shown is read at once, has a dot and does not pop up")
    func whileShown() {
        let store = makeStore()
        store.setShown(true)
        let id = store.record(.error, "Pull failed")
        #expect(store.list.unreadAlerts == 0)
        #expect(!store.popsUp(.error))
        #expect(store.fresh == [id])
        store.remove(id)
        #expect(store.fresh.isEmpty)
        #expect(store.list.entries.isEmpty)
    }

    @Test("a link runs once, and not when it is too old")
    func links() {
        let store = makeStore()
        let undo = NotificationAction(label: "Undo") { [clock] in clock.runs += 1 }
        let young = store.record(.success, "Discarded 3 lines", action: undo)
        store.runAction(young)
        store.runAction(young)
        #expect(clock.runs == 1)
        #expect(!store.offersAction(store.list.entries[0]))
        let old = store.record(.success, "Stashed", action: undo)
        clock.now += 121
        store.runAction(old)
        #expect(clock.runs == 1)
        // The next message lets go of what the old link holds.
        store.record(.info, "Fetched")
        #expect(store.list.entries.allSatisfy { $0.action == nil })
    }

    @Test("Clear All empties the list and the dots; ids go on")
    func clears() {
        let store = makeStore()
        let id = store.record(.error, "Failed")
        store.setShown(true)
        store.clear()
        #expect(store.list.entries.isEmpty)
        #expect(store.fresh.isEmpty)
        #expect(store.record(.info, "Fetched") > id)
    }
}
