import Testing

@testable import NibtreeKit

/// `src/lib/ignore/gitignore.test.ts`.
@Suite("Patterns of ignore files")
struct GitignoreTests {
    @Test("keeps plain paths, spaces inside and accents")
    func plain() {
        #expect(Gitignore.escaped("src/my file.txt") == "src/my file.txt")
        #expect(Gitignore.escaped("docs/résumé.md") == "docs/résumé.md")
        // An accent of its own belongs to the star before it for Swift, but not for git.
        #expect(Gitignore.escaped("a*\u{301}").map { Array($0.unicodeScalars) } == Array("a\\*\u{301}".unicodeScalars))
    }

    @Test("escapes what git reads as a pattern, and backslashes")
    func special() {
        #expect(Gitignore.escaped("a*b?c[d].txt") == "a\\*b\\?c\\[d].txt")
        #expect(Gitignore.escaped("back\\slash") == "back\\\\slash")
    }

    @Test("escapes a # or ! at the start and the spaces at the end")
    func ends() {
        #expect(Gitignore.escaped("#notes") == "\\#notes")
        #expect(Gitignore.escaped("!important") == "\\!important")
        #expect(Gitignore.escaped("name  ") == "name\\ \\ ")
        #expect(Gitignore.escaped(" leading") == " leading")
    }

    @Test("refuses names that a line cannot hold")
    func refused() {
        #expect(Gitignore.escaped("two\nlines") == nil)
        #expect(Gitignore.escaped("cr\r") == nil)
        #expect(Gitignore.escaped("") == nil)
    }

    @Test("files and folders begin at the top of the repository")
    func anchored() {
        #expect(Gitignore.filePattern("build/out.log") == "/build/out.log")
        #expect(Gitignore.filePattern("/#tmp") == "/#tmp")
        #expect(Gitignore.folderPattern("node_modules/") == "/node_modules/")
        #expect(Gitignore.folderPattern("my dir ") == "/my dir\\ /")
    }

    @Test("finds extensions, but none in names that begin or end with a dot")
    func extensions() {
        #expect(Gitignore.fileExtension(of: "a/b/c.tar.gz") == "gz")
        #expect(Gitignore.fileExtension(of: ".env") == nil)
        #expect(Gitignore.fileExtension(of: "Makefile") == nil)
        #expect(Gitignore.fileExtension(of: "trailing.") == nil)
        #expect(Gitignore.extensionPattern("logs/app.log") == "*.log")
        #expect(Gitignore.extensionPattern("weird.[x]") == "*.\\[x]")
    }

    @Test("offers the file, its folder and its extension; of a folder only itself")
    func choices() {
        #expect(
            Gitignore.choices(for: "src/app.log", isDir: false) == [
                IgnoreChoice(kind: .file, pattern: "/src/app.log", scopePath: "src/app.log"),
                IgnoreChoice(kind: .folder, pattern: "/src/", scopePath: "src"),
                IgnoreChoice(kind: .fileExtension, pattern: "*.log", scopePath: "src/app.log"),
            ])
        #expect(
            Gitignore.choices(for: "README", isDir: false)
                == [IgnoreChoice(kind: .file, pattern: "/README", scopePath: "README")])
        #expect(
            Gitignore.choices(for: "dist", isDir: true)
                == [IgnoreChoice(kind: .folder, pattern: "/dist/", scopePath: "dist")])
        #expect(Gitignore.choices(for: "", isDir: true).isEmpty)
        #expect(
            Gitignore.choices(for: "bad\nname.txt", isDir: false)
                == [IgnoreChoice(kind: .fileExtension, pattern: "*.txt", scopePath: "bad\nname.txt")])
        #expect(IgnoreMenu(repoRoot: "/w", path: "", isDir: true) == nil)
    }

    @Test("the words of what was added, and of the question about tracked files")
    func words() {
        let outcome = { (added: [String]) in
            IgnoreOutcome(ignoreFile: "/w/.gitignore", added: added, existing: [], trackedPaths: [])
        }
        #expect(IgnoreWords.added(outcome(["*.log"]), pattern: "*.log", to: .gitignore) == "Added *.log to .gitignore")
        #expect(
            IgnoreWords.added(outcome([]), pattern: "*.log", to: .exclude)
                == "*.log is already in .git/info/exclude")
        #expect(
            IgnoreWords.untrackQuestion(["a.log"]).message
                == "Tracked files stay tracked: a.log is still in git. Remove it from git with git rm --cached? "
                + "The files stay on disk, and the removal is committed like any other change.")
        #expect(
            IgnoreWords.untrackQuestion(["a.log", "b.log"]).message
                == "Tracked files stay tracked: 2 tracked files are still in git. Remove them from git with git rm "
                + "--cached? The files stay on disk, and the removal is committed like any other change.")
        #expect(IgnoreWords.untracked(["a.log"]) == "Removed a.log from git")
        #expect(IgnoreWords.untracked(["a.log", "b.log"]) == "Removed 2 files from git")
    }
}
