/// Settings > Editor > Tab limit (`src/lib/stores/tabLimit.ts`): past it, opening a file closes the file tab that was
/// used least recently. Unsaved and pinned tabs never close by it, so the strip may grow past it, and only files count.
enum TabLimit {
    static let none = 0
    /// Single tab mode: a new file takes the place of the one on the screen.
    static let single = 1

    /// The file tabs to close, the ones used longest ago first. `lastUsed` grows with each use; a tab without one is
    /// the oldest. `kept` is the tab that was just opened.
    static func evictions(
        from tabs: [EditorTab], lastUsed: [PathKey: Int], limit: Int, kept: String?
    ) -> [String] {
        guard limit > none else {
            return []
        }
        let files = tabs.enumerated().filter { TabKind.isFile($0.element.path) }
        let excess = files.count - limit
        guard excess > 0 else {
            return []
        }
        let keptKey = kept.map { PathKey($0) }
        let age = { (tab: EditorTab) in lastUsed[tab.key] ?? -1 }
        return files.filter { !$0.element.isDirty && !$0.element.isPinned && $0.element.key != keptKey }
            .sorted { (age($0.element), $0.offset) < (age($1.element), $1.offset) }
            .prefix(excess).map(\.element.path)
    }
}
