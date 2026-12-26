/// Unload hidden tabs. Only files sleep: their text is on disk.
extension FilesInEditor {
    /// Looks at the tabs now and then, as long as the window is there.
    func checkForSleep() {
        Task { [weak self] in
            while (try? await Task.sleep(for: TabSleep.checkInterval)) != nil, self != nil {
                self?.sleepHiddenTabs(at: .now)
            }
        }
    }

    /// Lets the texts of files go that no group showed for as long as the setting says. Each is looked at right before
    /// it goes, and nothing can happen in between, as this does not wait for anything.
    public func sleepHiddenTabs(at now: ContinuousClock.Instant) {
        let preferences = settings.preferences
        guard preferences[Preferences.unloadHiddenTabs] else {
            sleep = TabSleep()
            return
        }
        let shown = Set(tabs.groups.groups.compactMap(\.active).map { PathKey($0) })
        let entries = tabs.all.filter { TabKind.isFile($0.path) }.map { tab in
            TabSleep.Entry(
                key: tab.key, isShown: shown.contains(tab.key),
                canSleep: !tab.isDirty && file(at: tab.path)?.canSleep == true)
        }
        let delay = Duration.seconds(60 * preferences[Preferences.unloadHiddenTabsMinutes])
        for key in sleep.check(entries, at: now, delay: delay) {
            putToSleep(key)
        }
    }
}
