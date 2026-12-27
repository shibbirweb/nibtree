import Observation

/// Something about the settings files that the window shows, in the current app's words.
public struct SettingsProblem: Equatable, Sendable {
    public let title: String
    public let detail: String
}

/// A window's copy of the settings and of the layout (`src/lib/stores/settings.svelte.ts`). A save sends only what this
/// window changed since it last wrote or heard of a file. The core tells the other windows, so a setting reaches all of
/// them, but each keeps the layout keys of its own. A file that could not be read is never written to.
@MainActor
@Observable
public final class SettingsStore {
    public private(set) var preferences = Preferences()
    public private(set) var state = WindowState()
    /// Where the files are, once known.
    public private(set) var folder: String?
    /// Why a file could not be read. It is left as it is until someone reads it again or resets it.
    public private(set) var loadErrors: [ConfigName: String] = [:]
    /// Until it is closed.
    public private(set) var problem: SettingsProblem?
    /// Both files were read once. Before that nothing is written, and what is here are the defaults.
    public private(set) var isLoaded = false

    private let client: CoreClient
    private let windowLabel: String
    private let saveDelay: Duration
    /// Each file as this window last wrote or heard of it.
    @ObservationIgnored private var synced: [ConfigName: ConfigFile] = [:]
    @ObservationIgnored private var hasSaveFailed = false
    /// The wait before the next save, and the last write.
    @ObservationIgnored private var saving: Task<Void, Never>?
    @ObservationIgnored private var writing: Task<Void, Never>?
    @ObservationIgnored private var listening: Task<Void, Never>?

    public convenience init(client: CoreClient, windowLabel: String = CoreClient.mainWindow) {
        self.init(client: client, windowLabel: windowLabel, saveDelay: .milliseconds(200))
    }

    init(client: CoreClient, windowLabel: String, saveDelay: Duration) {
        self.client = client
        self.windowLabel = windowLabel
        self.saveDelay = saveDelay
        synced = [.settings: preferences.json, .state: state.json]
    }

    // MARK: Reading

    /// Reads both files, each on its own, so that a mistake in one does not reset the other.
    public func load() async {
        // From before the first read, so that no change after it is missed.
        let events = client.events(for: windowLabel)
        async let folder = try? client.configDir()
        async let settings: Void = read(.settings)
        async let state: Void = read(.state)
        self.folder = await folder
        _ = await (settings, state)
        isLoaded = true
        reportUnreadable()
        // Only what someone changed meanwhile: a save without a reason could end in the middle of a drag.
        if [ConfigName.state, .settings].contains(where: { isChanged($0) }) {
            save()
        }
        listen(to: events)
    }

    private func isChanged(_ file: ConfigName) -> Bool {
        !ConfigPatch.diff(from: synced[file] ?? [:], to: json(of: file)).isEmpty
    }

    /// Reads a file again after someone corrected it by hand.
    public func reload(_ file: ConfigName) async {
        await read(file)
        dismissIfReadable()
    }

    private func dismissIfReadable() {
        if loadErrors.isEmpty, !hasSaveFailed {
            problem = nil
        }
    }

    private func read(_ file: ConfigName) async {
        do {
            let value = try await client.loadConfig(configName: file)
            // The window shows before a slow core answers, so someone may have changed something already.
            let early = isLoaded
                ? ConfigPatch() : ConfigPatch.diff(from: synced[file] ?? [:], to: json(of: file))
            hold(value, as: file)
            synced[file] = json(of: file)
            loadErrors[file] = nil
            if !early.isEmpty {
                hold(.object(early.applied(to: json(of: file))), as: file)
            }
        } catch is CancellationError {
            return
        } catch {
            loadErrors[file] = WorkspaceStore.message(error)
        }
    }

    private func hold(_ value: JSONValue?, as file: ConfigName) {
        switch file {
        case .settings: preferences = Preferences(reading: value)
        case .state:
            let before = state
            state = WindowState(reading: value)
            state.openTabs.keepOrder(of: before.openTabs)
            state.recentFiles.keepOrder(of: before.recentFiles)
        }
    }

    private func json(of file: ConfigName) -> ConfigFile {
        switch file {
        case .settings: preferences.json
        case .state: state.json
        }
    }

    private func reportUnreadable() {
        let names = [ConfigName.settings, .state].filter { loadErrors[$0] != nil }.map { "\($0.rawValue).json" }
        if !names.isEmpty {
            problem = SettingsProblem(
                title: "\(names.joined(separator: " and ")) could not be read",
                detail: "It is left as it is. Open Settings to try again or reset it.")
        }
    }

    public func dismissProblem() {
        problem = nil
    }

    // MARK: Changing

    /// Changes a preference. It applies at once and is saved a moment later.
    public func set<Value: Sendable>(_ key: SettingKey<Value>, to value: Value) {
        preferences[key] = value
        save()
    }

    /// Changes the layout, the session or the lists of recent things.
    public func update(_ change: (inout WindowState) -> Void) {
        change(&state)
        save()
    }

    /// Changes the layout on the screen, as a drag does many times. `keepLayout` saves it, or any other change.
    public func adjust(_ change: (inout WindowState) -> Void) {
        change(&state)
    }

    /// The same for a preference, as a slider does: it applies at once.
    public func adjust<Value: Sendable>(_ key: SettingKey<Value>, to value: Value) {
        preferences[key] = value
    }

    /// The drag is over: one save.
    public func keepLayout() {
        save()
    }

    /// Every preference as it was at first, also when the file could not be read.
    public func resetPreferences() async {
        preferences = Preferences()
        await reset(.settings)
    }

    /// Replaces a `state.json` that could not be read with what this window knows.
    public func resetState() async {
        state.unknown = [:]
        await reset(.state)
    }

    private func reset(_ file: ConfigName) async {
        guard loadErrors[file] != nil else {
            save()
            return
        }
        loadErrors[file] = nil
        let next = json(of: file)
        synced[file] = next
        do {
            try await client.saveConfig(configName: file, value: .object(next))
            dismissIfReadable()
        } catch {
            reportSaving(error)
        }
    }

    // MARK: Saving

    /// Writes a moment after the last change.
    private func save() {
        saving?.cancel()
        saving = Task { [weak self, saveDelay] in
            try? await Task.sleep(for: saveDelay)
            if !Task.isCancelled {
                await self?.flush()
            }
        }
    }

    /// Writes now what this window changed, and returns when nothing is on its way to the files.
    public func flush() async {
        // A task of its own, as a newer change cancels the wait before a save but never the save.
        let next = Task { [before = writing] in
            await before?.value
            await writeFiles()
        }
        writing = next
        await next.value
    }

    private func writeFiles() async {
        guard isLoaded else {
            return
        }
        var failure: (any Error)?
        for file in [ConfigName.state, .settings] where loadErrors[file] == nil {
            do {
                try await write(file)
            } catch {
                failure = error
            }
        }
        if let failure {
            reportSaving(failure)
        } else if hasSaveFailed {
            hasSaveFailed = false
            problem = nil
        }
    }

    private func write(_ file: ConfigName) async throws {
        let (previous, next) = (synced[file] ?? [:], json(of: file))
        let patch = ConfigPatch.diff(from: previous, to: next)
        guard !patch.isEmpty else {
            return
        }
        synced[file] = next
        do {
            try await client.updateConfig(configName: file, patch: patch, window: windowLabel)
        } catch {
            // Sent again with the next save.
            if synced[file] == next {
                synced[file] = previous
            }
            throw error
        }
    }

    /// Once, until a save works again.
    private func reportSaving(_ error: any Error) {
        if !hasSaveFailed {
            hasSaveFailed = true
            problem = SettingsProblem(title: "Could not save settings", detail: WorkspaceStore.message(error))
        }
    }

    // MARK: Other windows

    private func listen(to events: AsyncStream<CoreEvent>) {
        listening?.cancel()
        listening = Task { [weak self] in
            for await event in events where event.name == ConfigChangedEvent.name {
                // One that cannot be read says nothing this window could use.
                if let change = try? event.payload(as: ConfigChangedEvent.self) {
                    self?.receive(change)
                }
            }
        }
    }

    /// Another window changed a file: its change, with what this one has not written yet on top.
    private func receive(_ change: ConfigChangedEvent) {
        let file = change.configName
        let patch = file == .state ? change.patch.without(WindowState.ownKeys) : change.patch
        guard loadErrors[file] == nil, !patch.isEmpty else {
            return
        }
        let (base, local) = patch.rebased(base: synced[file] ?? [:], local: json(of: file))
        synced[file] = base
        hold(.object(local), as: file)
    }

    /// The window closes: writes what is left.
    public func close() async {
        saving?.cancel()
        listening?.cancel()
        await flush()
    }
}
