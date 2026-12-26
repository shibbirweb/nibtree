/// A tab of the editor area (`FileTab` in `src/lib/stores/tabs.ts`).
public struct EditorTab: Hashable, Sendable {
    /// Absolute for a file, else what `TabKind` reads.
    public var path: String
    /// Shown in italics, and replaced by the next file that a single click opens.
    public var isPreview: Bool
    /// It has edits that are not saved.
    public var isDirty: Bool
    /// Kept at the start of the strip. Only closing it alone closes it: not the tab limit and not Close All.
    public var isPinned: Bool

    public init(path: String, isPreview: Bool = false, isDirty: Bool = false, isPinned: Bool = false) {
        self.path = path
        self.isPreview = isPreview
        self.isDirty = isDirty
        self.isPinned = isPinned
    }

    var key: PathKey { PathKey(path) }

    /// By the bytes of the path.
    public static func == (first: EditorTab, second: EditorTab) -> Bool {
        first.key == second.key && first.isPreview == second.isPreview && first.isDirty == second.isDirty
            && first.isPinned == second.isPinned
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(key)
    }
}

/// The tabs of one strip and the one that shows. Its functions change it as the ones of `tabs.ts` do.
public struct TabStripState: Equatable, Sendable {
    public internal(set) var tabs: [EditorTab] = []
    public internal(set) var active: String?

    public static func == (first: TabStripState, second: TabStripState) -> Bool {
        first.tabs == second.tabs && first.active.map { PathKey($0) } == second.active.map { PathKey($0) }
    }

    func index(of tabPath: String) -> Int? {
        let key = PathKey(tabPath)
        return tabs.firstIndex { $0.key == key }
    }

    public func has(_ tabPath: String) -> Bool { index(of: tabPath) != nil }

    public var activeIndex: Int? { active.flatMap { index(of: $0) } }

    var pinnedCount: Int { tabs.filter(\.isPinned).count }

    // MARK: Opening

    /// Shows a tab that is open, or opens one: in place of the preview tab, else after the active one but never among
    /// the pinned. `pin` opens a tab that stays.
    mutating func open(_ tabPath: String, pin: Bool) {
        if let index = index(of: tabPath) {
            if pin {
                tabs[index].isPreview = false
            }
            active = tabs[index].path
            return
        }
        let opened = EditorTab(path: tabPath, isPreview: !pin)
        if let preview = tabs.firstIndex(where: { $0.isPreview && !$0.isDirty }) {
            tabs[preview] = opened
        } else {
            tabs.insert(opened, at: max(activeIndex.map { $0 + 1 } ?? tabs.count, pinnedCount))
        }
        active = tabPath
    }

    /// Keep Open: a preview tab becomes one that stays.
    mutating func keep(_ tabPath: String) {
        if let index = index(of: tabPath) {
            tabs[index].isPreview = false
        }
    }

    /// Edits make a preview tab one that stays.
    mutating func setDirty(_ tabPath: String, _ isDirty: Bool) {
        guard let index = index(of: tabPath) else {
            return
        }
        tabs[index].isDirty = isDirty
        if isDirty {
            tabs[index].isPreview = false
        }
    }

    // MARK: Pinning and moving

    /// Pinned tabs first, each side in its order.
    mutating func putPinnedFirst() {
        let count = pinnedCount
        if !tabs.prefix(count).allSatisfy(\.isPinned) {
            tabs = tabs.filter(\.isPinned) + tabs.filter { !$0.isPinned }
        }
    }

    /// Pin Tab puts it after the pinned ones and keeps a preview open; Unpin Tab puts it before the others.
    mutating func setPinned(_ tabPath: String, _ isPinned: Bool) {
        guard let index = index(of: tabPath), tabs[index].isPinned != isPinned else {
            return
        }
        var tab = tabs.remove(at: index)
        tab.isPinned = isPinned
        if isPinned {
            tab.isPreview = false
        }
        tabs.insert(tab, at: pinnedCount)
    }

    /// Moves a tab to a gap: 0 is before the first tab, `tabs.count` after the last, as they were before the move. It
    /// stays on its side of the last pinned tab.
    mutating func move(_ tabPath: String, toGap gap: Int) {
        guard let index = index(of: tabPath) else {
            return
        }
        let boundary = pinnedCount
        let range = tabs[index].isPinned ? 0...boundary : boundary...tabs.count
        let place = SettingValues.clamped(gap, to: range)
        let target = place > index ? place - 1 : place
        if target != index {
            tabs.insert(tabs.remove(at: index), at: target)
        }
    }

    // MARK: Closing

    /// Closes tabs. The one that shows gives way to the next on its right, else on its left.
    mutating func close(_ tabPaths: [String]) {
        let closing = Set(tabPaths.map { PathKey($0) })
        if let index = activeIndex, closing.contains(tabs[index].key) {
            let isOpen = { (tab: EditorTab) in !closing.contains(tab.key) }
            active = (tabs[(index + 1)...].first(where: isOpen) ?? tabs[..<index].last(where: isOpen))?.path
        }
        tabs.removeAll { closing.contains($0.key) }
    }

    /// Close Others, without the pinned ones.
    func others(than tabPath: String) -> [String] {
        let key = PathKey(tabPath)
        return tabs.filter { !$0.isPinned && $0.key != key }.map(\.path)
    }

    /// Close to the Right, without the pinned ones.
    func right(of tabPath: String) -> [String] {
        guard let index = index(of: tabPath) else {
            return []
        }
        return tabs[(index + 1)...].filter { !$0.isPinned }.map(\.path)
    }

    /// Close All leaves the pinned ones.
    var unpinned: [String] { tabs.filter { !$0.isPinned }.map(\.path) }

    // MARK: Files that change their place

    /// Files were renamed or moved: their tabs follow in place. One that is open at the new path already takes the
    /// other in.
    mutating func follow(_ moves: PathIndex<String>) {
        let target = { (tabPath: String) in TabKind.isFile(tabPath) ? moves.moved(tabPath) ?? tabPath : tabPath }
        var seen: Set<PathKey> = []
        tabs = tabs.compactMap { tab in
            var tab = tab
            tab.path = target(tab.path)
            return seen.insert(tab.key).inserted ? tab : nil
        }
        active = active.map(target)
    }

    /// A text without a file was saved as one: its tab shows the file from now on. When the file has a tab already,
    /// that one stays.
    mutating func replace(_ tabPath: String, with newPath: String) {
        guard let index = index(of: tabPath) else {
            return
        }
        let isActive = activeIndex == index
        if has(newPath) {
            close([tabPath])
        } else {
            tabs[index] = EditorTab(path: newPath, isPinned: tabs[index].isPinned)
        }
        if isActive {
            active = newPath
        }
    }

    // MARK: Looking

    /// Next Tab (1) or Previous Tab (-1), going round. Without a tab on the screen it starts at an end.
    func neighbor(of shown: String?, step: Int) -> String? {
        guard !tabs.isEmpty else {
            return nil
        }
        guard let index = shown.flatMap({ index(of: $0) }) else {
            return tabs[step > 0 ? 0 : tabs.count - 1].path
        }
        return tabs[(index + step + tabs.count) % tabs.count].path
    }

    /// Whether a strip shows its one tab as a name in the middle: only in single tab mode, while the setting is on.
    /// `extraTabs` counts what is not one of its tabs, the Diff tab of part 31.
    public static func showsTitle(isOn: Bool, tabLimit: Int, tabCount: Int, extraTabs: Int = 0) -> Bool {
        isOn && tabLimit == TabLimit.single && tabCount + extraTabs == 1
    }
}
