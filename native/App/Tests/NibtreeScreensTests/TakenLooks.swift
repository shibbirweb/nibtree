import NibtreeKit

/// Stands in for `SharedLook` and remembers what windows gave it. The real one is the whole program's, and the windows
/// of other suites, which run at the same time, change it whenever a test waits.
@MainActor
final class TakenLooks {
    private(set) var all: [Preferences] = []

    func use(_ preferences: Preferences) {
        all.append(preferences)
    }
}
