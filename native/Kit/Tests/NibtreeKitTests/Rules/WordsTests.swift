import Testing

@testable import NibtreeKit

/// The cases of `openingProgress.test.ts`, the labels of `sections.test.ts`, and paths.
@Suite("Words and paths")
struct WordsTests {
    @Test("names the folder being opened")
    func opening() {
        #expect(OpeningProgress.baseName("/work/acme/") == "acme")
        #expect(OpeningProgress.baseName("/") == "/")
        #expect(OpeningProgress.title(folderPaths: ["/work/acme"]) == "Opening acme")
        #expect(OpeningProgress.title(folderPaths: ["/a", "/b", "/c"]) == "Opening 3 folders")
    }

    @Test("the card: what opens, and of several the one it is at")
    func openingCard() {
        let one = OpeningProgress.opening(folderPaths: ["/work/acme"], at: "/work/acme")
        #expect(one == OpeningProgress.Card(title: "Opening acme", step: "Looking for repositories..."))
        let two = OpeningProgress.opening(folderPaths: ["/a", "/b é"], at: "/b é")
        #expect(two == OpeningProgress.Card(title: "Opening 2 folders", step: "Looking for repositories in b é..."))
        #expect(OpeningProgress.adding(folderPath: "/work/acme/").title == "Adding acme")
    }

    @Test("counts the repositories still loading")
    func loading() {
        #expect(OpeningProgress.loadingChanges(done: 0, total: 5) == "Reading changes 1 of 5")
        #expect(OpeningProgress.loadingChanges(done: 4, total: 5) == "Reading changes 5 of 5")
        #expect(OpeningProgress.loadingChanges(done: 0, total: 1) == "Reading changes")
    }

    @Test("names the folder and the error when opening fails")
    func failure() {
        let failed = OpeningProgress.failure(folderPaths: ["/work/acme"], message: "No answer")
        #expect(failed == OpeningProgress.Failure(title: "Could not open acme", detail: "/work/acme\nNo answer"))
        // The core's own message names the path already.
        let gone = "Folder does not exist: /work/gone"
        #expect(
            OpeningProgress.failure(folderPaths: ["/work/gone"], message: gone)
                == OpeningProgress.Failure(title: "Could not open gone", detail: gone))
        #expect(
            OpeningProgress.failure(folderPaths: ["/a", "/b"], message: "boom")
                == OpeningProgress.Failure(title: "Could not open 2 folders", detail: "/a\n/b\nboom"))
        #expect(
            OpeningProgress.failure(folderPaths: [], message: " ")
                == OpeningProgress.Failure(title: "Could not open the workspace", detail: "Unknown error"))
    }

    @Test("cuts a path into its name and folder, also at an accent of its own")
    func paths() {
        func parts(_ path: String) -> [String] {
            let (name, directory) = FilePath.split(path)
            return [name, directory]
        }
        #expect(parts("src/lib/api.ts") == ["api.ts", "src/lib"])
        #expect(parts("README.md") == ["README.md", ""])
        #expect(parts("文件夹/子 文件夹/🌱 é.txt") == ["🌱 é.txt", "文件夹/子 文件夹"])
        #expect(FilePath.split("a/\u{301}b").directory == "a")
        #expect(FilePath.withoutTrailingSlashes("/wörk é//") == "/wörk é")
    }

    @Test("the folder on the command line: the first argument that is no option, made absolute")
    func startArguments() {
        func folder(_ arguments: String...) -> String? {
            StartArguments.folderPath(["/Applications/program"] + arguments, workingFolder: "/work/here/")
        }
        #expect(folder() == nil)
        #expect(folder("--check", "-x") == nil)
        #expect(folder("--check", "/work/é b") == "/work/é b")
        #expect(folder("some folder") == "/work/here/some folder")
        #expect(folder("") == nil)
    }

    @Test("names the branch or the detached commit, in each place's own words")
    func branch() {
        let detached = Samples.head(branch: nil)
        let nothing = Samples.head(branch: nil, shortId: nil)
        #expect(ChangeWords.branch(Samples.head()) == "main")
        #expect(ChangeWords.branch(detached) == "detached at abc1234")
        #expect(ChangeWords.branch(nothing) == "detached")
        #expect(ChangeWords.branch(nil) == "")
        #expect(ChangeWords.headerBranch(Samples.head()) == "main")
        #expect(ChangeWords.headerBranch(detached) == "HEAD detached at abc1234")
        #expect(ChangeWords.headerBranch(nothing) == "No branch")
        #expect(ChangeWords.headerBranch(nil) == "No branch")
        #expect(ChangeWords.statusBranch(detached) == "detached abc1234")
        #expect(ChangeWords.statusBranch(nil) == nil)
    }

    @Test("labels operations in progress")
    func operation() {
        #expect(ChangeWords.operation(.merge) == "Merging")
        #expect(ChangeWords.operation(.rebase) == "Rebasing")
        #expect(ChangeWords.operation(OpKind.none) == nil)
        #expect(ChangeWords.operation(.unknown("new")) == nil)
        #expect(ChangeWords.operation(nil) == nil)
    }

    @Test("a row's tooltip says the change, both paths of a rename and a submodule's note")
    func rowTitle() {
        let renamed = Samples.file("new é.md", staged: .renamed, unstaged: nil, origPath: "old é.md")
        #expect(ChangeWords.rowTitle(renamed, kind: .renamed, note: "") == "Renamed: old é.md -> new é.md")
        #expect(ChangeWords.rowTitle(Samples.file("a"), kind: nil, note: "") == "Conflicted: a")
        let change = SubmoduleChange(newCommits: true, modifiedContent: false, untrackedContent: true)
        let note = ChangeWords.submodule(change)
        #expect(note == "new commits, untracked content")
        #expect(ChangeWords.rowTitle(Samples.file("kit"), kind: .modified, note: note) == "Modified: kit (\(note))")
        #expect(ChangeWords.submodule(nil) == "")
    }

    @Test("one change, several changes")
    func count() {
        #expect(ChangeWords.count(1, "change", "changes") == "1 change")
        #expect(ChangeWords.count(0, "change", "changes") == "0 changes")
    }
}
