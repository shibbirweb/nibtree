import Testing

@testable import NibtreeKit

/// The cases of `tabSleep.test.ts`; the choices of minutes are in the tests of the settings.
@Suite("Tab sleep")
struct TabSleepTests {
    private let start = ContinuousClock.now

    /// Checks one or more tabs at a minute, with 15 minutes as the delay.
    private func check(
        _ sleep: inout TabSleep, _ minute: Int, _ entries: (String, isShown: Bool, canSleep: Bool)...
    ) -> [String] {
        let entries = entries.map { TabSleep.Entry(key: PathKey($0.0), isShown: $0.isShown, canSleep: $0.canSleep) }
        return sleep.check(entries, at: start + .seconds(60 * minute), delay: .seconds(15 * 60)).map(\.path)
    }

    @Test("begins to count when a hidden tab is first seen")
    func counts() {
        var sleep = TabSleep()
        let results = [0, 14, 15].map { check(&sleep, $0, ("/a", true, true), ("/b", false, true)) }
        #expect(results == [[], [], ["/b"]])
    }

    @Test("a tab that shows never sleeps, and counts again from then")
    func shown() {
        var sleep = TabSleep()
        var results = [0, 60].map { check(&sleep, $0, ("/a", true, true)) }
        results += [70, 75].map { check(&sleep, $0, ("/a", false, true)) }
        #expect(results == [[], [], [], ["/a"]])
        // It showed for a moment between two checks.
        sleep.note(shown: [PathKey("/a")], at: start + .seconds(76 * 60))
        let after = check(&sleep, 80, ("/a", false, true))
        #expect(after == [])
    }

    @Test("one that cannot sleep stays, closed ones are forgotten, renamed ones are not")
    func others() {
        var sleep = TabSleep()
        let results = [0, 60].map { check(&sleep, $0, ("/dirty", false, false), ("/b", true, true)) }
        #expect(results == [[], []])
        sleep.follow { $0.path == "/b" ? PathKey("/c") : $0 }
        #expect(sleep.lastShown[PathKey("/c")] != nil)
        _ = check(&sleep, 61, ("/c", false, true))
        #expect(sleep.lastShown.keys.map(\.path) == ["/c"])
    }
}
