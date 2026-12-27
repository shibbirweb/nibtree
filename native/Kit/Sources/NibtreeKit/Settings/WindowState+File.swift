extension WindowState {
    /// The state in a file; nil when there is none yet.
    init(reading file: JSONValue?) {
        let data = file?.fields ?? [:]
        let isOn = { (key: String) in data[key]?.bool ?? true }
        let size = { (key: String, usual: Double, range: ClosedRange<Double>) in
            data[key]?.number.map { SettingValues.clamped($0, to: range) } ?? usual
        }
        // Older files call it `recentRepos`; null counts as not there.
        let folders = data["recentFolders"].flatMap { $0 == .null ? nil : $0 } ?? data["recentRepos"]
        recentFolders = Array((folders?.texts ?? []).prefix(Self.mostRecent))
        recentWorkspaces = Array(
            (data["recentWorkspaces"]?.items ?? []).map(\.texts).filter { $0.count > 1 }.prefix(Self.mostRecent))
        lastSession = data["lastSession"]?.texts ?? []
        lastSessionFile = data["lastSessionFile"]?.text
        isSessionRecorded = data["lastSession"]?.items != nil
        recentWorkspaceFiles = Array((data["recentWorkspaceFiles"]?.texts ?? []).prefix(Self.mostRecent))
        lastRunVersion = data["lastRunVersion"]?.text
        skippedVersion = data["skippedVersion"]?.text
        activeRepositories = data["activeRepos"]?.fields?.compactMapValues(\.text) ?? [:]
        followsOpenTab = isOn("activeRepoAuto")
        let versions = (data["scriptNodeVersions"]?.fields ?? [:]).compactMapValues(\.text).filter { !$0.value.isEmpty }
        // The core sorts a file's keys, so the current app keeps the last ones by name too.
        scriptNodeVersions = Dictionary(
            uniqueKeysWithValues: versions.sorted { $0.key < $1.key }.suffix(Self.mostNodeVersions)
                .map { ($0.key, $0.value) })

        isRightOpen = isOn("explorerOpen")
        rightPanel = data["rightPanel"]?.text.flatMap { SidePanel(rawValue: $0) } ?? .files
        // Null is a closed side; anything else that is no panel is the usual one.
        leftPanel = data["leftPanel"] == .null
            ? nil : data["leftPanel"]?.text.flatMap { SidePanel(rawValue: $0) } ?? .changes
        isLeftBarVisible = isOn("leftBarVisible")
        isRightBarVisible = isOn("rightBarVisible")
        activityLayout = ActivityLayout(reading: data["activityLayout"])
        leftWidth = size("sidebarWidth", 260, 120...2000)
        rightWidth = size("explorerWidth", 260, 120...2000)
        diffSplitRatio = size("diffSplitRatio", 0.5, 0.15...0.85)
        threePaneSplit = ThreeSplit(reading: data["threePaneSplit"])
        mergeStackHeight = size("mergeStackHeight", 0, 0...4000)
        mergeStackRatio = size("mergeStackRatio", 0.5, 0.15...0.85)
        commitInfoHeight = size("commitInfoHeight", 260, 80...2000)
        terminalHeight = size("terminalHeight", 260, 80...2000)
        terminalListWidth = size("terminalListWidth", 180, 120...1200)
        changesListWidth = size("changesListWidth", 320, 160...2000)
        isChangesListVisible = isOn("changesListVisible")
        markdownPreviewRatio = size("markdownPreviewRatio", 0.5, 0.15...0.85)
        recentCommands = Self.commands(data["recentCommands"])
        openTabs = OpenTabs(reading: data["openTabs"])
        recentFiles = RecentFileLists(reading: data["recentFileLists"])

        later = data.filter { Self.laterKeys.contains($0.key) }
        // The current app once kept both files in one place.
        unknown = data.filter { !Self.keys.contains($0.key) && !Preferences.names.contains($0.key) }
        // Each side shows only panels whose icon is on it.
        panels.follow(activityLayout)
    }

    /// Ids of commands, each once. One this version does not know stays: a later one may.
    private static func commands(_ json: JSONValue?) -> [String] {
        var seen: Set<String> = []
        let ids = (json?.texts ?? []).filter { !$0.isEmpty && $0.utf16.count <= 100 && seen.insert($0).inserted }
        return Array(ids.prefix(mostRecentCommands))
    }

    /// The whole file.
    var json: [String: JSONValue] {
        let known: [String: JSONValue] = [
            "recentFolders": .texts(recentFolders),
            "recentWorkspaces": .array(recentWorkspaces.map { .texts($0) }),
            "lastSession": .texts(lastSession),
            "lastSessionFile": Self.text(lastSessionFile),
            "recentWorkspaceFiles": .texts(recentWorkspaceFiles),
            "lastRunVersion": Self.text(lastRunVersion),
            "skippedVersion": Self.text(skippedVersion),
            "activeRepos": .object(activeRepositories.mapValues(JSONValue.string)),
            "activeRepoAuto": .bool(followsOpenTab),
            "scriptNodeVersions": .object(scriptNodeVersions.mapValues(JSONValue.string)),
            "recentCommands": .texts(recentCommands),
            "openTabs": openTabs.json,
            "recentFileLists": recentFiles.json,
        ]
        return unknown.merging(later) { $1 }.merging(known) { $1 }.merging(layout) { $1 }
    }

    private var layout: [String: JSONValue] {
        [
            "explorerOpen": .bool(isRightOpen),
            "rightPanel": .string(rightPanel.rawValue),
            "leftPanel": Self.text(leftPanel?.rawValue),
            "leftBarVisible": .bool(isLeftBarVisible),
            "rightBarVisible": .bool(isRightBarVisible),
            "activityLayout": activityLayout.json,
            "sidebarWidth": .number(leftWidth),
            "explorerWidth": .number(rightWidth),
            "diffSplitRatio": .number(diffSplitRatio),
            "threePaneSplit": .array([.number(threePaneSplit.first), .number(threePaneSplit.second)]),
            "mergeStackHeight": .number(mergeStackHeight),
            "mergeStackRatio": .number(mergeStackRatio),
            "commitInfoHeight": .number(commitInfoHeight),
            "terminalHeight": .number(terminalHeight),
            "terminalListWidth": .number(terminalListWidth),
            "changesListWidth": .number(changesListWidth),
            "changesListVisible": .bool(isChangesListVisible),
            "markdownPreviewRatio": .number(markdownPreviewRatio),
        ]
    }

    private static func text(_ value: String?) -> JSONValue {
        value.map(JSONValue.string) ?? .null
    }
}
