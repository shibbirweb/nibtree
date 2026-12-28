import Testing

@testable import NibtreeKit

/// Which paths an action sends, and the words of its question and menus (`mutations.ts`, `RepoSection.svelte`).
@Suite("Files of the Changes list")
struct FileStatusTests {
    private let edited = Samples.file("src/a.ts")
    private let new = Samples.file("new.ts", unstaged: .untracked)
    private let renamed = Samples.file("b.ts", staged: .renamed, unstaged: nil, origPath: "a.ts")
    private var submodule: FileStatus {
        FileStatus(
            path: "libs/kit", origPath: nil, staged: nil, unstaged: .modified, conflicted: false,
            submodule: SubmoduleChange(newCommits: true, modifiedContent: false, untrackedContent: false))
    }

    @Test("unstaging a rename sends both paths, each once")
    func unstagePaths() {
        #expect(ChangePaths.unstage([renamed, edited, renamed]) == ["b.ts", "a.ts", "src/a.ts"])
    }

    @Test("a discard restores tracked files and deletes untracked ones; submodules and conflicts are left out")
    func discardPaths() {
        let files = [edited, new, submodule, renamed, Samples.file("c", unstaged: nil, conflicted: true)]
        let paths = ChangePaths.discard(ChangePaths.discardable(files))
        #expect(paths.tracked == ["src/a.ts"])
        #expect(paths.untracked == ["new.ts"])
    }

    @Test("a yes holds only for what is still as it was asked about")
    func stillDiscardable() {
        let asked = [edited, new]
        let left = { (now: [FileStatus]) in ChangePaths.stillDiscardable(asked, now: now).map(\.path) }
        #expect(left([edited, new]) == ["src/a.ts", "new.ts"])
        // Committed.
        #expect(left([edited]) == ["src/a.ts"])
        // Staged, and changed again after that: git knows it now.
        #expect(left([edited, Samples.file("new.ts", staged: .added, unstaged: nil)]) == ["src/a.ts"])
        #expect(left([Samples.file("new.ts", staged: .added, unstaged: .modified)]).isEmpty)
        // Taken out of git: a yes to losing changes was none to deleting the file.
        #expect(left([Samples.file("src/a.ts", staged: .deleted, unstaged: .untracked)]).isEmpty)
        #expect(left([Samples.file("src/a.ts", unstaged: nil, conflicted: true)]).isEmpty)
        // Another spelling of the accent is another file.
        let accent = Samples.file("caf\u{E9}", unstaged: .untracked)
        #expect(
            ChangePaths.stillDiscardable([accent], now: [Samples.file("cafe\u{301}", unstaged: .untracked)]).isEmpty)
    }

    @Test("the question of a discard")
    func question() {
        let one = DiscardWords.question([edited], repoName: "web")
        #expect(one.title == "Discard Changes")
        #expect(one.message == "Unstaged changes to a.ts will be lost. This cannot be undone.")
        #expect(one.confirmLabel == "Discard" && one.isDanger)
        #expect(
            DiscardWords.question([new], repoName: nil).message
                == "new.ts is untracked and will be deleted. This cannot be undone.")
        let several = DiscardWords.question([edited, new], repoName: "web")
        #expect(several.title == "Discard Changes in 2 Files")
        #expect(
            several.message == "Unstaged changes in 2 files in web will be lost. 1 untracked file will be deleted. "
                + "This cannot be undone.")
        #expect(
            DiscardWords.question([new, new, edited], repoName: nil).message
                == "Unstaged changes in 3 files will be lost. 2 untracked files will be deleted. "
                + "This cannot be undone.")
        #expect(
            DiscardWords.question([edited, edited], repoName: nil).message
                == "Unstaged changes in 2 files will be lost. This cannot be undone.")
    }

    @Test("what is told after it")
    func note() {
        #expect(DiscardWords.note(discarded: 1, left: 0) == WorkspaceNote(.success, "Changes discarded"))
        #expect(DiscardWords.note(discarded: 3, left: 0).title == "Discarded changes in 3 files")
        #expect(DiscardWords.note(discarded: 0, left: 1).title == "Nothing was discarded")
        #expect(
            DiscardWords.note(discarded: 1, left: 2).detail
                == "2 files changed in git meanwhile and stayed as they are.")
    }

    // MARK: The menus

    private func words(_ lines: [ChangesMenuLine]) -> [String] {
        lines.map { line in
            switch line {
            case .separator: "-"
            case .item(let item): item.label + (item.isDisabled ? " (off)" : "")
            case .ignore(let menu): ([IgnoreMenu.label] + menu.choices.map(\.pattern)).joined(separator: " ")
            }
        }
    }

    private func menu(_ file: FileStatus, _ group: ChangeGroup, isBusy: Bool = false) -> [String] {
        words(ChangesMenu.lines(for: file, in: group, repoRoot: "/w", isBusy: isBusy))
    }

    @Test("the menu of a file by its group; what a later part brings is off")
    func fileMenu() {
        let ending = ["-", "Add to .gitignore /src/a.ts /src/ *.ts", "Shelve Changes... (off)", "-", "Copy Path"]
        #expect(menu(edited, .unstaged) == ["Stage", "Discard Changes..."] + ending)
        #expect(menu(edited, .staged) == ["Unstage"] + ending)
        #expect(menu(edited, .unstaged, isBusy: true) == ["Stage (off)", "Discard Changes... (off)"] + ending)
        #expect(
            menu(edited, .conflicts)
                == ["Resolve in Merge Tool (off)", "Show All Conflicts... (off)", "-", "Copy Path"])
        #expect(
            menu(submodule, .unstaged) == [
                "Stage", "-", "Open as Repository (off)", "Update Submodule (off)", "Update to Latest Remote (off)",
                "-", "Add to .gitignore /libs/kit /libs/", "-", "Copy Path",
            ])
    }

    @Test("the menu of a repository")
    func repositoryMenu() {
        #expect(
            words(ChangesMenu.lines(isActive: false, hasConflicts: true)) == [
                "Resolve Conflicts... (off)", "-", "Set as Active Repository", "Copy Repository Path",
            ])
        #expect(words(ChangesMenu.lines(isActive: true, hasConflicts: false)) == ["Copy Repository Path"])
    }
}
