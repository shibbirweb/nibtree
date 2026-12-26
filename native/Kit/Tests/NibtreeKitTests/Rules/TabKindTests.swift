import Testing

@testable import NibtreeKit

/// The cases of `commitTabs`, `gitTabs`, `branchTabs`, `compareTabs`, `terminalTabs` and `untitledTabs` in `src/lib`,
/// with their paths as the current app writes them.
@Suite("Kinds of tabs")
struct TabKindTests {
    private static let id = "a9f492bf1c2d3e4f5a6b7c8d9e0f1a2b3c4d5e6f"

    /// Path, kind, name and tooltip.
    private static let known: [(String, TabKind, String, String)] = [
        ("commit:\(id)@/work/app", .commit(repoRoot: "/work/app", commitId: id), "a9f492bf", "Commit a9f492bf (app)"),
        (
            "git-fileHistory:%2Fwork%2Fapp|src%2Fa%7Cb%20c.ts",
            .git(.fileHistory(repoRoot: "/work/app", filePath: "src/a|b c.ts")), "History: a|b c.ts",
            "History of src/a|b c.ts (app)"
        ),
        (
            "git-lineHistory:%2Fwork%2Fapp|src%2Fmain.ts|3-9",
            .git(.lineHistory(repoRoot: "/work/app", filePath: "src/main.ts", lines: 3...9)),
            "History: main.ts:3-9", "History of lines 3-9 of src/main.ts (app)"
        ),
        (
            "git-compare:%2Fwork%2Fapp|README.md|feature%2Fx",
            .git(.compare(repoRoot: "/work/app", filePath: "README.md", revision: "feature/x")),
            "README.md vs feature/x", "README.md at feature/x compared with the working copy (app)"
        ),
        (
            "git-shelf:%2Fwork%2Fapp|dir%2Fnew%20file.txt|1727780000000-0",
            .git(.shelf(repoRoot: "/work/app", filePath: "dir/new file.txt", shelfId: "1727780000000-0")),
            "Shelved: new file.txt", "dir/new file.txt in shelved changes (app)"
        ),
        ("git-reflog:%2Fwork%2Fa%7Cpp", .git(.reflog(repoRoot: "/work/a|pp")), "Reflog: a|pp", "Reflog of a|pp"),
        (
            "branches-compare:%2Fwork%2Fapp|feature%2Fa%7Cb|main",
            .branch(.compare(repoRoot: "/work/app", branchName: "feature/a|b", baseName: "main")),
            "feature/a|b vs main", "feature/a|b compared with main (app)"
        ),
        (
            "branches-worktree:%2Fwork%2Fapp|origin%2Frelease%201",
            .branch(.worktree(repoRoot: "/work/app", revision: "origin/release 1")),
            "origin/release 1 vs Working Tree", "origin/release 1 compared with the working tree (app)"
        ),
        (
            "branches-changes:%2Fwork%2Fapp", .branch(.changes(repoRoot: "/work/app")), "Changes: app",
            "Uncommitted changes in app"
        ),
        (
            "compare-files:f%2Fw%2Fx%2Fa.ts|f%2Fw%2Fy%2Fa.ts", .compare(.file("/w/x/a.ts"), .file("/w/y/a.ts")),
            "a.ts (x) vs a.ts (y)", "/w/x/a.ts compared with /w/y/a.ts"
        ),
        (
            "compare-files:c3|f%2Fw%2F%C3%A9.ts", .compare(.clipboard(3), .file("/w/é.ts")), "Clipboard vs é.ts",
            "the clipboard compared with /w/é.ts"
        ),
        ("terminal:42", .terminal(42), "Terminal", "Terminal"),
        ("untitled:k3j2x9", .untitled, "Untitled", "Untitled (not saved to a file yet)"),
    ]

    @Test("reads every kind, and names it")
    func reads() {
        for (path, kind, name, tooltip) in Self.known {
            #expect(TabKind(of: path) == kind, "\(path)")
            #expect(!TabKind.isFile(path), "\(path)")
            #expect(TabTitle(of: path) == TabTitle(name, tooltip), "\(path)")
        }
        #expect(TabTitle.revisionLabel(Self.id) == "a9f492bf")
        #expect(TabTitle.revisionLabel("main") == "main")
    }

    @Test("what does not read as a kind is a file")
    func files() {
        let paths = [
            "/work/app/src/main.ts", "/work/terminal:1", "commit:not-a-hash@/repo", "commit:\(Self.id)@",
            "commit:notes.md", "git-other:a|b", "git-fileHistory:%2Fwork", "git-lineHistory:%2Fwork|a.ts|9-3",
            "git-lineHistory:%2Fwork|a.ts|0-3", "git-compare:%2Fwork|a.ts", "git-compare:%E0%A4%A|a.ts|main",
            "git-reflog:", "git-reflog:%2Fwork|extra", "branches-other:%2Fwork|main", "branches-compare:%2Fwork|main",
            "branches-compare:%2Fwork|main|", "branches-worktree:%2Fwork", "branches-worktree:%2Fwork|a|b",
            "branches-worktree:%E0%A4%A|main", "branches-changes:", "branches-changes:%2Fwork|main",
            "compare-files:f%2Fa", "compare-files:frelative|f%2Fb", "compare-files:cx|f%2Fb",
            "compare-files:f%E0%A4%A|f%2Fb", "terminal:", "terminal:0", "terminal:-3", "terminal:1.5", "terminal:01",
            "terminal:12abc", "terminal:99999999999999999", "untitled:", "untitled:../x", "",
        ]
        for path in paths {
            #expect(TabKind(of: path) == .file, "\(path)")
        }
    }

    @Test("a folder takes its files, comparisons and repositories along, never a terminal")
    func closing() {
        let closes = { (path: String, folder: String) in TabKind.closes(path, with: folder) }
        for (path, kind, _, _) in Self.known where kind.repoRoot != nil {
            #expect(closes(path, "/work"), "\(path)")
            #expect(!closes(path, "/work/ap"), "\(path)")
        }
        #expect(closes("/w/a.ts", "/w"))
        #expect(!closes("/wx/a.ts", "/w"))
        #expect(closes("compare-files:c1|f%2Fw%2Fone%2Fa.ts", "/w/one"))
        #expect(!closes("compare-files:f%2Fw%2Ftwo%2Fa.ts|f%2Fw%2Ftwo%2Fb.ts", "/w/one"))
        #expect(!closes("terminal:1", "/"))
        #expect(!closes("untitled:abc1", "/"))
    }

    @Test("writes parts of a path as JavaScript does")
    func percentCode() {
        #expect(PercentCode.encoded("/w/a|b é.ts") == "%2Fw%2Fa%7Cb%20%C3%A9.ts")
        #expect(PercentCode.encoded("-_.!~*'()") == "-_.!~*'()")
        for text in ["/w/日本 🌳%20", "", "a%"] {
            #expect(PercentCode.decoded(PercentCode.encoded(text)) == text)
        }
        #expect(PercentCode.decoded("%e9") == nil)
        #expect(PercentCode.decoded("%2") == nil)
        #expect(PercentCode.decoded("%zz") == nil)
        #expect(PercentCode.decoded("%c3%a9") == "é")
    }
}
