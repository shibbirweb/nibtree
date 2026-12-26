import Testing

@testable import NibtreeKit

/// The cases of `untitledTabs.test.ts`.
@Suite("Untitled tabs")
struct UntitledTabsTests {
    @Test("paths are Untitled tabs, never files, and differ")
    func paths() {
        let path = UntitledTab.newPath(now: 1_700_000_000_000, random: 0.5)
        #expect(TabKind(of: path) == .untitled)
        #expect(UntitledTab.newPath(now: 1, random: 0.1) != UntitledTab.newPath(now: 1, random: 0.2))
        #expect(UntitledTab.newPath(now: 1, random: 0) == "untitled:10000")
        #expect(TabKind(of: UntitledTab.newPath()) == .untitled)
    }

    @Test("the title is the first line with text in it")
    func titles() {
        #expect(UntitledTab.title(of: "") == "Untitled")
        #expect(UntitledTab.title(of: "\n  \n\t") == "Untitled")
        #expect(UntitledTab.title(of: "\n\n  Shopping list  \nmilk") == "Shopping list")
        #expect(UntitledTab.title(of: "a\t\tb") == "a b")
        let long = UntitledTab.title(of: String(repeating: "x", count: 100))
        #expect(long.count == 32 && long.hasSuffix("..."))
        // Whole characters, of 8 units each.
        let family = "👩‍👩‍👧"
        #expect(UntitledTab.title(of: String(repeating: family, count: 20)) == "\(family)\(family)\(family)...")
    }

    @Test("the name a save offers is safe, has an ending and is not hidden")
    func names() {
        #expect(UntitledTab.suggestedName(for: "") == "untitled.txt")
        #expect(UntitledTab.suggestedName(for: "{ } ()") == "untitled.txt")
        #expect(
            UntitledTab.suggestedName(for: "Meeting notes: Monday/Tuesday") == "Meeting notes Monday Tuesday.txt")
        #expect(UntitledTab.suggestedName(for: "function foo() {") == "function foo.txt")
        #expect(UntitledTab.suggestedName(for: "todo.md\n- one") == "todo.md")
        #expect(UntitledTab.suggestedName(for: "...env") == "env.txt")
        #expect(UntitledTab.suggestedName(for: "日本語 é") == "日本語 é.txt")
    }
}
