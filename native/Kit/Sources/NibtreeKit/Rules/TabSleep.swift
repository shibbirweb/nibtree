/// Settings > Editor > Unload hidden tabs (`src/lib/stores/tabSleep.ts`): a file that no group showed for a while gives
/// its text and its views back. Its tab stays, and showing it reads the file again, at its old place.
struct TabSleep {
    /// How often the open tabs are looked at.
    static let checkInterval = Duration.seconds(30)

    struct Entry {
        let key: PathKey
        /// A group shows it.
        let isShown: Bool
        /// Nothing would be lost, and nothing is under way with it.
        let canSleep: Bool
    }

    /// When each tab was last seen on the screen.
    private(set) var lastShown: [PathKey: ContinuousClock.Instant] = [:]

    /// Notes which tabs show now, and returns the ones that were hidden for at least `delay`. One seen for the first
    /// time begins to count now, and closed ones are forgotten.
    mutating func check(_ entries: [Entry], at now: ContinuousClock.Instant, delay: Duration) -> [PathKey] {
        let open = Set(entries.map(\.key))
        lastShown = lastShown.filter { open.contains($0.key) }
        var sleeping: [PathKey] = []
        for entry in entries {
            guard !entry.isShown, let since = lastShown[entry.key] else {
                lastShown[entry.key] = now
                continue
            }
            if entry.canSleep, now - since >= delay {
                sleeping.append(entry.key)
            }
        }
        return sleeping
    }

    /// These show now, between two checks.
    mutating func note(shown: some Sequence<PathKey>, at now: ContinuousClock.Instant) {
        for key in shown {
            lastShown[key] = now
        }
    }

    /// Files have other paths now.
    mutating func follow(_ moved: (PathKey) -> PathKey) {
        lastShown = Dictionary(lastShown.map { (moved($0.key), $0.value) }, uniquingKeysWith: { max($0, $1) })
    }
}
