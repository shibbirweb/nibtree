import Testing

@testable import NibtreeUI

/// toast.svelte.ts's times, its limit and what the pointer does, on a clock that the test moves.
@Suite("ToastStore")
@MainActor
struct ToastStoreTests {
    /// A clock that stands still until the test moves it.
    @MainActor
    private final class Hand {
        private var now = Duration.zero
        private var lastId = 0
        private var works: [Int: (at: Duration, work: NToastClock.Work)] = [:]

        var clock: NToastClock {
            NToastClock { [self] wait, work in
                lastId += 1
                let id = lastId
                works[id] = (now + wait, work)
                return { [self] in works[id] = nil }
            }
        }

        func move(_ step: Duration) {
            now += step
            let due = works.filter { $0.value.at <= now }.sorted { $0.value.at < $1.value.at }
            for (id, entry) in due {
                works[id] = nil
                entry.work()
            }
        }
    }

    @MainActor
    private final class Heard {
        var titles: [String] = []
    }

    private func make() -> (store: NToastStore, hand: Hand, heard: Heard) {
        let (hand, heard) = (Hand(), Heard())
        let store = NToastStore(clock: hand.clock) { heard.titles.append($0.title) }
        return (store, hand, heard)
    }

    @Test("a toast goes after its kind's time, one with an action later")
    func times() {
        let (store, hand, _) = make()
        store.show(.success, "Pushed")
        store.show(.success, "Stashed", action: NToastAction(label: "Undo") {})
        store.show(.error, "Failed")
        store.show(.info, "Short", timeout: .milliseconds(100))
        hand.move(.milliseconds(100))
        #expect(store.items.map(\.title) == ["Pushed", "Stashed", "Failed"])
        hand.move(.milliseconds(3400))
        #expect(store.items.map(\.title) == ["Stashed", "Failed"])
        hand.move(.milliseconds(4500))
        #expect(store.items.map(\.title) == ["Failed"])
        hand.move(.milliseconds(1000))
        #expect(store.items.isEmpty)
    }

    @Test("it waits under the pointer and goes 2.5 seconds after the pointer left")
    func hold() {
        let (store, hand, _) = make()
        let toastId = store.show(.success, "Pushed")
        store.hold(toastId, true)
        hand.move(.seconds(60))
        #expect(store.items.count == 1)
        store.hold(toastId, false)
        hand.move(.milliseconds(2499))
        #expect(store.items.count == 1)
        hand.move(.milliseconds(1))
        #expect(store.items.isEmpty)
        store.hold(toastId, false)
        #expect(store.items.isEmpty)
    }

    @Test("at most four show; the oldest goes early")
    func most() {
        let (store, hand, _) = make()
        for title in ["one", "two", "three", "four", "five"] {
            store.show(.warning, title)
        }
        #expect(store.items.map(\.title) == ["two", "three", "four", "five"])
        hand.move(.seconds(6))
        #expect(store.items.isEmpty)
    }

    @Test("an action closes its toast, then runs once")
    func action() {
        let (store, _, _) = make()
        let heard = Heard()
        let undo = NToastAction(label: "Undo") { heard.titles.append("Undo") }
        let toastId = store.show(.success, "Stashed", action: undo)
        store.runAction(toastId)
        store.runAction(toastId)
        #expect(store.items.isEmpty)
        #expect(heard.titles == ["Undo"])
    }

    @Test("every message is announced as it shows, and one kept off the screen is not")
    func announces() {
        let (store, _, heard) = make()
        store.show(.info, "Fetched")
        store.onShow = { $0.kind == .error }
        store.show(.info, "Quiet")
        store.show(.error, "Loud")
        #expect(heard.titles == ["Fetched", "Loud"])
        #expect(store.items.map(\.title) == ["Fetched", "Loud"])
    }

    @Test("VoiceOver hears the kind, the title and the detail; an empty detail or source is none")
    func words() {
        let (store, _, _) = make()
        store.show(.error, "Push failed", detail: " rejected\n", source: "")
        store.show(.success, "Pushed", detail: "  ")
        #expect(store.items.map { NToastStore.spoken($0) } == ["Error, Push failed, rejected", "Done, Pushed"])
        #expect(store.items[0].source == nil)
        #expect(store.items[1].detail == nil)
    }
}
