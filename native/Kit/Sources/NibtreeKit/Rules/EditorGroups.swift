/// A group of tabs with a strip of its own.
public struct EditorGroup: Equatable, Identifiable, Sendable {
    public let id: Int
    public internal(set) var strip = TabStripState()

    public var tabs: [EditorTab] { strip.tabs }
    public var active: String? { strip.active }
}

/// The groups of the editor area (`src/lib/stores/editorGroups.ts`). There is one until part 18 splits it; the functions
/// take a group's id from the start.
public struct EditorGroups: Equatable, Sendable {
    /// Never empty. The first one also has the Diff tab and the Log.
    public private(set) var groups = [EditorGroup(id: 0)]
    /// The id of the group that has the keyboard, or had it last.
    public private(set) var focusedId = 0

    public subscript(groupId: Int) -> EditorGroup? {
        groups.first { $0.id == groupId }
    }

    public var focused: EditorGroup { self[focusedId] ?? groups[0] }

    /// Every tab once, the first group's first.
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

    /// Where an open goes: to the group that has the tab, the focused one first, else to the focused one.
    func target(of tabPath: String) -> Int {
        if focused.strip.has(tabPath) {
            return focused.id
        }
        return groups.first { $0.strip.has(tabPath) }?.id ?? focused.id
    }

    /// Changes one group, or each of them.
    mutating func change(_ groupId: Int?, _ edit: (inout TabStripState) -> Void) {
        for index in groups.indices where groupId == nil || groups[index].id == groupId {
            edit(&groups[index].strip)
        }
    }

    /// Opens or shows a tab in a group, which gets the focus. An unknown group is the focused one.
    mutating func open(_ tabPath: String, in groupId: Int, pin: Bool) {
        focusedId = self[groupId]?.id ?? focused.id
        change(focusedId) { $0.open(tabPath, pin: pin) }
    }

    mutating func focus(_ groupId: Int) {
        if self[groupId] != nil {
            focusedId = groupId
        }
    }

    /// The place of the group that has a tab, the focused one first.
    func place(of tabPath: String) -> Int? {
        let groupId = target(of: tabPath)
        return groups.firstIndex { $0.id == groupId && $0.strip.has(tabPath) }
    }

    /// Closes what is past the tab limit. The tab that shows never closes by it, nor `kept`, the one just opened.
    mutating func apply(limit: Int, lastUsed: [PathKey: Int], kept: String?) {
        // With several groups (part 18) their tabs count together.
        for index in groups.indices {
            var tabs = groups[index].tabs
            if let active = groups[index].strip.activeIndex {
                tabs[active].isPinned = true
            }
            let evicted = TabLimit.evictions(from: tabs, lastUsed: lastUsed, limit: limit, kept: kept)
            if !evicted.isEmpty {
                groups[index].strip.close(evicted)
            }
        }
    }
}
