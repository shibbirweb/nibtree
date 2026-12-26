/// Where the caret and the view were in a file's tab. Lines and columns count from 0.
public struct TabPosition: Hashable, Sendable {
    public var line: Int
    public var column: Int
    /// The line at the top of the view, also a part of one.
    public var topLine: Double

    public init(line: Int, column: Int, topLine: Double) {
        self.line = line
        self.column = column
        self.topLine = topLine
    }

    /// No line is near this: a file changed by hand must not hold huge numbers.
    private static let most = 10_000_000.0

    init?(reading json: JSONValue?) {
        let count = { (key: String) -> Double? in
            json?[key]?.number.flatMap { $0 < 0 ? nil : min(Self.most, $0) }
        }
        guard let line = count("line").map({ Int($0) }) else {
            return nil
        }
        let topLine = count("topLine").map { SettingValues.rounded($0 * 100) / 100 }
        self.init(
            line: line, column: count("column").map { Int($0) } ?? 0, topLine: topLine ?? Double(max(0, line - 5)))
    }

    var json: JSONValue {
        .object([
            "line": .number(Double(line)), "column": .number(Double(column)), "topLine": .number(topLine),
        ])
    }
}

/// The tabs that a workspace had, to open them again (`src/lib/stores/tabSession.ts`): only paths, flags and places,
/// for a file is read when its tab first shows.
struct TabSession: Equatable, Sendable {
    struct Tab: Equatable, Sendable {
        var path: String
        var isPreview = false
        var isPinned = false
        var position: TabPosition?

        static func == (first: Tab, second: Tab) -> Bool {
            WorkspacePaths.isSame(first.path, second.path) && first.isPreview == second.isPreview
                && first.isPinned == second.isPinned && first.position == second.position
        }
    }

    struct Group: Equatable, Sendable {
        var tabs: [Tab] = []
        /// The tab that showed, when it is one of `tabs`.
        var active: String?

        func has(_ tabPath: String) -> Bool {
            tabs.contains { WorkspacePaths.isSame($0.path, tabPath) }
        }

        static func == (first: Group, second: Group) -> Bool {
            first.tabs == second.tabs && first.active.map { PathKey($0) } == second.active.map { PathKey($0) }
        }
    }

    /// More than anyone keeps open.
    static let mostTabs = 50
    static let longestPath = 4096

    /// In the order of the layout. Only the one of an empty session has no tabs.
    private(set) var groups: [Group]
    /// Of several groups, by their places in `groups`.
    private(set) var layout: GroupLayout?
    private(set) var focused = 0

    var isEmpty: Bool { groups[0].tabs.isEmpty }
    /// Every path in it, the first group's first.
    var paths: [String] { groups.flatMap { $0.tabs.map(\.path) } }

    /// `groups` are numbered by their places, in `layout` too; without one they sit side by side. Groups without tabs
    /// are left out.
    init(_ groups: [Group] = [], layout: GroupLayout? = nil, focused: Int = 0) {
        let kept = groups.indices.filter { !groups[$0].tabs.isEmpty }
        guard kept.count > 1 else {
            self.groups = [kept.first.map { groups[$0] } ?? groups.first ?? Group()]
            return
        }
        let trimmed = (layout ?? .row(Array(groups.indices))).keeping(Set(kept)) ?? .row(kept)
        let order = trimmed.groupIds
        self.groups = order.map { groups[$0] }
        self.layout = trimmed.renamed { order.firstIndex(of: $0) ?? 0 }
        self.focused = order.firstIndex(of: focused) ?? 0
    }

    /// A tab a session may hold: a file by its absolute path, or a text without a file.
    static func isSavable(_ tabPath: String) -> Bool {
        if tabPath.utf8.first == UInt8(ascii: "/") {
            return (2...longestPath).contains(tabPath.utf16.count) && !tabPath.utf8.contains(0)
        }
        return TabKind(of: tabPath) == .untitled
    }

    // MARK: The file

    /// Nil when there is no tab in it that can be used.
    init?(reading json: JSONValue?) {
        guard let data = json?.fields else {
            return nil
        }
        let first = Self.group(json)
        if let others = data["groups"]?.items {
            let groups = [first] + others.prefix(GroupLayout.mostGroups - 1).map { Self.group($0) }
            self.init(
                groups, layout: GroupLayout(reading: data["layout"], count: groups.count),
                focused: data["focused"]?.number.flatMap { Int(exactly: $0) } ?? 0)
        } else {
            // Before there were more than two groups, the other one had a key of its own.
            self.init([first, Self.group(data["right"])], focused: data["rightFocused"] == .bool(true) ? 1 : 0)
        }
        if isEmpty {
            return nil
        }
    }

    private static func group(_ json: JSONValue?) -> Group {
        var seen: Set<PathKey> = []
        var group = Group()
        for entry in json?["tabs"]?.items ?? [] where group.tabs.count < mostTabs {
            guard let path = entry["path"]?.text, isSavable(path), seen.insert(PathKey(path)).inserted else {
                continue
            }
            group.tabs.append(
                Tab(
                    path: path, isPreview: entry["preview"] == .bool(true), isPinned: entry["pinned"] == .bool(true),
                    position: TabPosition(reading: entry["position"])))
        }
        group.active = json?["active"]?.text.flatMap { seen.contains(PathKey($0)) ? $0 : nil }
        return group
    }

    var json: JSONValue {
        var data = Self.json(of: groups[0])
        if groups.count > 1, let layout {
            data["groups"] = .array(groups.dropFirst().map { JSONValue.object(Self.json(of: $0)) })
            data["layout"] = layout.json
            data["focused"] = .number(Double(focused))
        }
        return .object(data)
    }

    private static func json(of group: Group) -> [String: JSONValue] {
        [
            "active": group.active.map(JSONValue.string) ?? .null,
            "tabs": .array(
                group.tabs.map { tab -> JSONValue in
                    .object([
                        "path": .string(tab.path), "preview": .bool(tab.isPreview), "pinned": .bool(tab.isPinned),
                        "position": tab.position?.json ?? .null,
                    ])
                }),
        ]
    }

    // MARK: Saving and opening again

    /// Of the tabs that are open: those `saves` takes, with the places known of them.
    init(of open: EditorGroups, positions: [PathKey: TabPosition], saves: (String) -> Bool) {
        let groups = open.groups.map { group in
            let tabs = group.tabs.filter { saves($0.path) && Self.isSavable($0.path) }.prefix(Self.mostTabs)
            var saved = Group(
                tabs: tabs.map {
                    Tab(
                        path: $0.path, isPreview: $0.isPreview, isPinned: $0.isPinned, position: positions[$0.key])
                })
            saved.active = group.active.flatMap { saved.has($0) ? $0 : nil }
            return saved
        }
        self.init(groups, focused: open.groups.firstIndex { $0.id == open.focused.id } ?? 0)
    }

    /// The tabs that are still there: `exists` answers for each of `paths`. Fewer answers, as after an error, are a no.
    /// Without the tab that showed, the first one left does.
    func restorable(exists: [Bool], isInWorkspace: (String) -> Bool) -> TabSession {
        var answers = exists[...]
        let left = groups.map { group in
            var kept = group
            kept.tabs = group.tabs.filter { tab in (answers.popFirst() ?? false) && isInWorkspace(tab.path) }
            kept.active = group.active.flatMap { kept.has($0) ? $0 : nil } ?? kept.tabs.first?.path
            return kept
        }
        return TabSession(left, layout: layout, focused: focused)
    }

    /// The session to open once it is known which tabs have a text that was kept (`sessionWithKept`). Without
    /// `reopensAll` only those come back. A kept one that is not in the session, as the window closed before it was
    /// saved, joins the first group. Nil when there is nothing to open.
    static func withKept(_ session: TabSession?, _ keptPaths: [String], reopensAll: Bool) -> TabSession? {
        let kept = Set(keptPaths.map { PathKey($0) })
        var groups = (session?.groups ?? [Group()]).map { group in
            let tabs = reopensAll ? group.tabs : group.tabs.filter { kept.contains(PathKey($0.path)) }
            var picked = Group(tabs: tabs)
            picked.active = group.active.flatMap { picked.has($0) ? $0 : nil }
            return picked
        }
        let present = Set(groups.flatMap { $0.tabs.map { PathKey($0.path) } })
        groups[0].tabs += keptPaths.filter { !present.contains(PathKey($0)) && isSavable($0) }.map { Tab(path: $0) }
        for index in groups.indices where groups[index].active == nil {
            groups[index].active = groups[index].tabs.first?.path
        }
        let result = TabSession(groups, layout: session?.layout, focused: session?.focused ?? 0)
        return result.isEmpty ? nil : result
    }

    /// All tabs in one group, each once, with the tab that showed in the focused group (`mergeGroups`).
    var merged: Group {
        var seen: Set<PathKey> = []
        let tabs = groups.flatMap(\.tabs).filter { seen.insert(PathKey($0.path)).inserted }
        return Group(tabs: tabs, active: groups[focused].active ?? groups[0].active)
    }
}

/// The sessions of the workspaces that were open last, by the workspace's id.
public struct OpenTabs: Equatable, Sendable {
    static let mostWorkspaces = 30

    /// The one saved last is the last.
    private(set) var order: [String] = []
    private var sessions: [String: TabSession] = [:]

    subscript(workspaceId: String) -> TabSession? { sessions[workspaceId] }

    init() {}

    /// The core sorts a file's keys, so the order of a file is the one of the names. Whoever holds the last order puts
    /// it back with `keepOrder`.
    init(reading json: JSONValue?) {
        let known = (json?.fields ?? [:]).filter { !$0.key.isEmpty && $0.key.utf16.count <= 4 * TabSession.longestPath }
        let read = known.compactMapValues { TabSession(reading: $0) }
        order = Array(read.keys.sorted().suffix(Self.mostWorkspaces))
        sessions = read.filter { order.contains($0.key) }
    }

    var json: JSONValue { .object(sessions.mapValues(\.json)) }

    /// Keeps a workspace's tabs as the last ones saved; none forgets it. The oldest go when there are too many.
    mutating func save(_ session: TabSession, for workspaceId: String) {
        order.removeAll { $0 == workspaceId }
        if session.isEmpty {
            sessions[workspaceId] = nil
        } else {
            order.append(workspaceId)
            sessions[workspaceId] = session
        }
        for oldest in order.dropLast(Self.mostWorkspaces) {
            sessions[oldest] = nil
        }
        order = Array(order.suffix(Self.mostWorkspaces))
    }

    /// Read again after another window's change: the workspaces keep the order they had, new ones come last.
    mutating func keepOrder(of before: OpenTabs) {
        let known = before.order.filter { sessions[$0] != nil }
        order = known + order.filter { !known.contains($0) }
    }
}
