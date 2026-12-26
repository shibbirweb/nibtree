/// A group of tabs with a strip of its own.
public struct EditorGroup: Equatable, Identifiable, Sendable {
    public let id: Int
    public internal(set) var strip = TabStripState()

    public var tabs: [EditorTab] { strip.tabs }
    public var active: String? { strip.active }
}

/// The groups of the editor area (`src/lib/stores/editorGroups.ts`). A file may be open in several of them; any other
/// tab, such as a commit, a terminal or an Untitled text, is in one only. A group's id never changes.
public struct EditorGroups: Equatable, Sendable {
    /// Never empty, from the left to the right and from the top down. The first one also has the Diff tab and the Log.
    public private(set) var groups = [EditorGroup(id: 0)]
    /// Where each group sits; its leaves are exactly the groups.
    public private(set) var layout = GroupLayout.group(0)
    /// The id of the group that has the keyboard, or had it last.
    public private(set) var focusedId = 0
    /// The id the next new group gets.
    private(set) var nextId = 1

    init() {}

    public subscript(groupId: Int) -> EditorGroup? {
        groups.first { $0.id == groupId }
    }

    public var focused: EditorGroup { self[focusedId] ?? groups[0] }

    public var focusedIndex: Int { groups.firstIndex { $0.id == focused.id } ?? 0 }

    /// Every tab once, the first group's first. Edits are marked alike in all of them.
    var allTabs: [EditorTab] {
        if groups.count == 1 {
            return groups[0].tabs
        }
        var seen: Set<PathKey> = []
        return groups.flatMap(\.tabs).filter { seen.insert($0.key).inserted }
    }

    /// The tabs that are in no group of `next` any more.
    func closed(in next: EditorGroups) -> [EditorTab] {
        let open = Set(next.allTabs.map(\.key))
        return allTabs.filter { !open.contains($0.key) }
    }

    /// The groups that have a tab.
    func holders(of tabPath: String) -> [Int] {
        groups.filter { $0.strip.has(tabPath) }.map(\.id)
    }

    /// The one after a group, going round; nil with one group.
    func other(than groupId: Int) -> Int? {
        guard groups.count > 1 else {
            return nil
        }
        // As in the current app, the first one follows a group that is not there.
        let index = groups.firstIndex { $0.id == groupId } ?? -1
        return groups[(index + 1) % groups.count].id
    }

    /// Where an open goes: to the group that has the tab, the focused one first, else to the focused one. `toSide`,
    /// for Open to the Side, is the next group, or the one that a split would make.
    func target(of tabPath: String, toSide: Bool = false) -> Int {
        if toSide {
            return other(than: focused.id) ?? (groups.count < GroupLayout.mostGroups ? nextId : focused.id)
        }
        if focused.strip.has(tabPath) {
            return focused.id
        }
        return groups.first { $0.strip.has(tabPath) }?.id ?? focused.id
    }

    /// The place of the group that has a tab, the focused one first (`sideOf`).
    func place(of tabPath: String) -> Int? {
        let groupId = target(of: tabPath)
        return groups.firstIndex { $0.id == groupId && $0.strip.has(tabPath) }
    }

    // MARK: Tabs

    /// Changes one group, or each of them.
    mutating func change(_ groupId: Int?, _ edit: (inout TabStripState) -> Void) {
        for index in groups.indices where groupId == nil || groups[index].id == groupId {
            edit(&groups[index].strip)
        }
    }

    /// Opens or shows a tab in a group, which gets the focus. When it is the next new one, the focused group splits to
    /// make it. An unknown group is the focused one.
    mutating func open(_ tabPath: String, in groupId: Int, pin: Bool, _ direction: GroupLayout.Direction = .right) {
        make(groupId, from: focused.id, direction)
        let target = self[groupId]?.id ?? focused.id
        if !TabKind.isFile(tabPath) {
            for group in groups where group.id != target {
                change(group.id) { $0.close([tabPath]) }
            }
        }
        focusedId = target
        // Edits belong to the file: a tab of it that is new here has them too, or closing the other would lose them.
        let isDirty = allTabs.contains { $0.isDirty && $0.key == PathKey(tabPath) }
        change(target) { strip in
            strip.open(tabPath, pin: pin)
            if isDirty {
                strip.setDirty(tabPath, true)
            }
        }
    }

    mutating func focus(_ groupId: Int) {
        if self[groupId] != nil {
            focusedId = groupId
        }
    }

    // MARK: Groups

    /// Adds a group when it is the next one and there is room, by a split of another.
    private mutating func make(_ groupId: Int, from anchorId: Int, _ direction: GroupLayout.Direction) {
        guard groupId == nextId, groups.count < GroupLayout.mostGroups else {
            return
        }
        groups.append(EditorGroup(id: groupId))
        nextId += 1
        arrange(layout.splitting(anchorId, with: groupId, direction))
    }

    /// Takes a layout, and puts the groups in its order. Those it lacks go.
    private mutating func arrange(_ next: GroupLayout) {
        layout = next
        groups = next.groupIds.compactMap { groupId in groups.first { $0.id == groupId } }
    }

    private mutating func keep(_ kept: Set<Int>) {
        arrange(layout.keeping(kept) ?? .group(groups[0].id))
    }

    /// Groups without tabs close, but not the last one, nor the first one while `keepsFirst`: it shows the Diff tab or
    /// the Log. The focus goes to the neighbor.
    mutating func dropEmpty(keepsFirst: Bool) {
        let kept = groups.enumerated().filter { !$0.element.tabs.isEmpty || ($0.offset == 0 && keepsFirst) }
            .map(\.element.id)
        guard kept.count < groups.count else {
            return
        }
        let index = focusedIndex
        keep(kept.isEmpty ? [groups[0].id] : Set(kept))
        if self[focusedId] == nil {
            focusedId = groups[min(index, groups.count - 1)].id
        }
    }

    /// Split Right and Split Down need a tab on the screen and room for one more group.
    func canSplit(_ shown: String?) -> Bool {
        shown != nil && groups.count < GroupLayout.mostGroups
    }

    /// The focused group splits, and the tab opens in the new one too, or moves there when it can be in one only.
    mutating func split(_ tabPath: String?, _ direction: GroupLayout.Direction) {
        if let tabPath, canSplit(tabPath) {
            open(tabPath, in: nextId, pin: true, direction)
        }
    }

    /// Moves a tab to the next group, which is made on the right when there is none. It keeps its marks.
    mutating func move(_ tabPath: String, from groupId: Int) {
        guard let source = self[groupId]?.strip, let index = source.index(of: tabPath) else {
            return
        }
        let target = other(than: groupId) ?? nextId
        make(target, from: groupId, .right)
        guard self[target] != nil else {
            return
        }
        var tab = source.tabs[index]
        tab.isPreview = false
        change(groupId) { $0.close([tabPath]) }
        open(tabPath, in: target, pin: true)
        change(target) { strip in
            if let place = strip.index(of: tabPath) {
                strip.tabs[place] = tab
            }
        }
    }

    /// Close Group: the group goes with its tabs.
    mutating func close(group groupId: Int) {
        guard groups.count > 1, self[groupId] != nil else {
            return
        }
        let next = other(than: groupId)
        keep(Set(groups.map(\.id)).subtracting([groupId]))
        if focusedId == groupId {
            focusedId = next ?? groups[0].id
        }
    }

    /// A line between groups was dragged.
    mutating func setRatio(_ ratio: Double, at path: String) {
        layout = layout.settingRatio(ratio, at: Substring(path))
    }

    /// Split editor was turned off: one group with every tab, and the focused group's on the screen.
    mutating func merge() {
        guard groups.count > 1 else {
            return
        }
        let (tabs, active, firstId) = (allTabs, focused.active ?? groups[0].active, groups[0].id)
        keep([firstId])
        change(nil) { strip in
            strip.tabs = tabs
            strip.active = active
        }
        focusedId = firstId
    }
}

/// The tab limit over all groups (`groupEvictions`).
extension EditorGroups {
    private struct Entry {
        let groupId: Int
        let tab: EditorTab
    }

    /// Closes what is past the tab limit, whose count is the one of all groups together: the tabs used longest ago. The
    /// one that a group shows never closes by it, nor `kept`, the one just opened in the focused group.
    mutating func apply(limit: Int, lastUsed: [PathKey: Int], kept: String?) {
        let entries = groups.flatMap { group in
            group.tabs.enumerated().map { place, tab in
                var tab = tab
                tab.isPinned = tab.isPinned || place == group.strip.activeIndex
                return Entry(groupId: group.id, tab: tab)
            }
        }
        let (keptKey, keptGroup) = (kept.map { PathKey($0) }, focused.id)
        let evicted = TabLimit.evicted(entries.map(\.tab), lastUsed: lastUsed, limit: limit) { index in
            entries[index].groupId == keptGroup && entries[index].tab.key == keptKey
        }
        for (groupId, closing) in Dictionary(grouping: evicted.map { entries[$0] }, by: \.groupId) {
            change(groupId) { $0.close(closing.map(\.tab.path)) }
        }
    }
}

/// The groups of a saved session (`restoredGroups`).
extension EditorGroups {
    /// `dirty` are the tabs with a text that was kept.
    init(restoring session: TabSession, dirty: Set<PathKey>) {
        let saved = Array(session.groups.prefix(GroupLayout.mostGroups))
        let ids = Array(saved.indices)
        groups = zip(ids, saved).map { groupId, group in
            var strip = TabStripState()
            strip.tabs = group.tabs.map {
                EditorTab(
                    path: $0.path, isPreview: $0.isPreview, isDirty: dirty.contains(PathKey($0.path)),
                    isPinned: $0.isPinned)
            }
            strip.active = group.active
            strip.putPinnedFirst()
            return EditorGroup(id: groupId, strip: strip)
        }
        nextId = saved.count
        focusedId = ids.contains(session.focused) ? session.focused : 0
        let wanted = session.layout ?? .row(ids)
        arrange(wanted.groupIds.sorted() == ids ? wanted : .row(ids))
        dropEmpty(keepsFirst: false)
    }
}
