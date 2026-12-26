import Testing

@testable import NibtreeKit

/// The cases of `tabLimit.test.ts`; the ones of the setting are in `PreferencesTests`.
@Suite("Tab limit")
struct TabLimitTests {
    private func evictions(
        _ tabs: [EditorTab], used: [String: Int] = [:], limit: Int, kept: String? = nil
    ) -> [String] {
        let lastUsed = Dictionary(uniqueKeysWithValues: used.map { (PathKey($0.key), $0.value) })
        return TabLimit.evictions(from: tabs, lastUsed: lastUsed, limit: limit, kept: kept)
    }

    private func tabs(_ paths: String...) -> [EditorTab] { paths.map { EditorTab(path: $0) } }

    @Test("closes nothing without a limit or under it")
    func under() {
        #expect(evictions(tabs("/a", "/b"), limit: TabLimit.none, kept: "/b") == [])
        #expect(evictions(tabs("/a", "/b"), limit: 2, kept: "/b") == [])
    }

    @Test("closes what was used longest ago first; a tab never shown is the oldest, then its place counts")
    func order() {
        let four = tabs("/a", "/b", "/c", "/d")
        #expect(evictions(four, used: ["/a": 5, "/b": 1, "/c": 3, "/d": 9], limit: 2, kept: "/d") == ["/b", "/c"])
        #expect(evictions(tabs("/a", "/b", "/c"), used: ["/a": 2], limit: 2, kept: "/c") == ["/b"])
        #expect(evictions(tabs("/old", "/new"), used: ["/old": 1], limit: TabLimit.single, kept: "/new") == ["/old"])
    }

    @Test("never closes unsaved or pinned tabs or the new one, and goes over the limit instead")
    func keeps() {
        let (dirty, pinned) = (EditorTab(path: "/dirty", isDirty: true), EditorTab(path: "/pinned", isPinned: true))
        #expect(evictions([dirty, pinned] + tabs("/new"), limit: 1, kept: "/new") == [])
        #expect(evictions([dirty] + tabs("/clean", "/new"), limit: 1, kept: "/new") == ["/clean"])
    }

    @Test("only files count and close")
    func others() {
        let mixed = tabs("terminal:1", "commit:abcd@/w", "/a", "/b")
        #expect(evictions(mixed, limit: 2, kept: "/b") == [])
        #expect(evictions(mixed, limit: 1, kept: "/b") == ["/a"])
    }
}
