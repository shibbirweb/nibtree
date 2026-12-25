import Testing

@testable import NibtreeKit

/// The most telling cases of `menuState.test.ts`; `MenuCasesTests` has every item in many windows.
@Suite("Menu states")
struct MenuStateTests {
    private func state(_ change: (inout MenuInputs) -> Void) -> MenuState {
        var inputs = MenuInputs()
        inputs.folderCount = 1
        var repository = MenuInputs.Repository()
        repository.branch = "main"
        repository.changes = 2
        repository.remotes = 1
        inputs.repository = repository
        change(&inputs)
        return MenuState(inputs)
    }

    @Test("Save needs an edited file on screen, Save All any edited file")
    func saving() {
        let clean = state { $0.editorFile = MenuInputs.EditorFile() }
        #expect(!clean.isEnabled(.fileSave))
        #expect(clean.isEnabled(.fileRevert))
        let dirty = state { inputs in
            inputs.editorFile = MenuInputs.EditorFile()
            inputs.editorFile?.isDirty = true
            inputs.dirtyCount = 1
        }
        #expect(dirty.isEnabled(.fileSave))
        #expect(dirty.isEnabled(.fileSaveAll))
        let elsewhere = state { $0.dirtyCount = 1 }
        #expect(!elsewhere.isEnabled(.fileSave))
        #expect(elsewhere.isEnabled(.fileSaveAll))
    }

    @Test("names what is ahead and behind, and what is going on")
    func names() {
        let ahead = state { inputs in
            inputs.repository?.ahead = 1
            inputs.repository?.behind = 2
        }
        #expect(ahead[.gitPush]?.text == "Push (1 ahead)...")
        #expect(ahead[.gitPull]?.text == "Pull (2 behind)...")
        let level = state { _ in }
        #expect(level[.gitPush]?.text == "Push...")
        let rebase = state { inputs in
            inputs.repository?.operation = .rebase
            inputs.repository?.conflicts = 2
        }
        #expect(rebase[.gitContinueOp] == MenuItemState(false, text: "Continue Rebase"))
        #expect(rebase[.gitAbortOp] == MenuItemState(true, text: "Abort Rebase"))
        #expect(rebase[.gitSkipCommit] == MenuItemState(true))
        #expect(!rebase.isEnabled(.gitPull))
        let folders = state { $0.folderCount = 2 }
        #expect(folders[.fileCloseFolder]?.text == "Close Workspace")
    }

    @Test("a line or submenu shows while one of its items does")
    func depends() {
        let resting = state { _ in }
        #expect(resting.isShown(with: []))
        #expect(!resting.isShown(with: [.gitContinueOp, .gitAbortOp]))
        let conflicts = state { $0.repository?.conflicts = 1 }
        #expect(conflicts.isShown(with: [.gitContinueOp, .gitResolveConflicts]))
        #expect(resting.isShown(with: [.gitGithubShare]))
        let plain = state { $0.repository = nil }
        #expect(!plain.isShown(with: [.gitGithubShare]))
    }

    @Test("git items that would wait are off while git runs, the ones that only show something are on")
    func busy() {
        let busy = state { $0.repository?.isBusy = true }
        for command in [CommandId.gitFetch, .gitPush, .gitCommit, .gitBisectGood] {
            #expect(!busy.isEnabled(command), "\(command)")
        }
        #expect(busy.isEnabled(.gitShowLog))
        #expect(CommandId.gitPush.waitsForGit)
        #expect(!CommandId.gitClone.waitsForGit)
        #expect(!CommandId.fileSave.waitsForGit)
    }

    @Test("an operation a newer core names is none of the menu's")
    func unknownOperation() {
        let unknown = state { $0.repository?.operation = .unknown("graft") }
        #expect(!unknown.isVisible(.gitContinueOp))
        #expect(!unknown.isEnabled(.gitMerge))
    }
}
