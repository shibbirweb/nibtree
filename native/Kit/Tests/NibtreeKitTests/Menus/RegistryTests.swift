import Testing

@testable import NibtreeKit

/// The cases of `registry.test.ts`, without the palette's list (part 25).
@Suite("Commands")
struct RegistryTests {
    private var idle: MenuInputs {
        var inputs = MenuInputs()
        inputs.folderCount = 1
        var repository = MenuInputs.Repository()
        repository.branch = "main"
        repository.ahead = 2
        repository.remotes = 1
        inputs.repository = repository
        inputs.shownView = .file
        inputs.editorFile = MenuInputs.EditorFile()
        inputs.tabCount = 1
        inputs.wordWrap = true
        return inputs
    }

    private func view(_ id: CommandId, _ change: (inout MenuInputs) -> Void = { _ in }) -> CommandView? {
        var inputs = idle
        change(&inputs)
        return CommandView.all(inputs: inputs).first { $0.command.id == id }
    }

    @Test("every command is there once")
    func once() {
        let ids = CommandRegistry.commands.map(\.id)
        #expect(ids.count == CommandId.allCases.count)
        #expect(Set(ids).count == ids.count)
    }

    @Test("shows what the menu shows now")
    func views() {
        #expect(view(.gitPush)?.title == "Push (2 ahead)")
        #expect(view(.gitPush)?.reason == nil)
        #expect(view(.viewWordWrap)?.isChecked == true)
        #expect(view(.gitCommit)?.isChecked == nil)
        #expect(view(.fileCloseFolder) { $0.folderCount = 2 }?.title == "Close Workspace")
        #expect(view(.gitContinueOp) == nil)
        #expect(view(.gitContinueOp) { $0.repository?.operation = .merge }?.title == "Continue Merge")
        #expect(CommandView.all(inputs: idle, custom: [.gitPush: "F5"]).contains { $0.keys == "F5" })
    }

    @Test("says why a command cannot run")
    func reasons() {
        #expect(view(.codeLineComment)?.reason == "Needs a text editor")
        let reading = view(.codeLineComment) { inputs in
            inputs.editor.isFocused = true
            inputs.editor.isInText = true
        }
        #expect(reading?.reason == "The editor is read-only")
        #expect(view(.codeGoToLine) { $0.editor.isFocused = true }?.reason == "Needs the cursor in the editor")
        #expect(view(.gitCommit) { $0 = MenuInputs() }?.reason == "Open a folder first")
        #expect(view(.navGoBack) { $0 = MenuInputs() }?.reason == "Open a folder first")
        #expect(view(.navGoBack)?.isEnabled == true)
        #expect(view(.appSettings) { $0 = MenuInputs() }?.isEnabled == true)
        #expect(view(.fileClearRecent)?.reason == "Nothing recent")
        #expect(view(.gitCommit) { $0.repository = nil }?.reason == "Needs a Git repository")
        #expect(view(.gitCommit) { $0.repository?.isBusy = true }?.reason == "Git is busy")
        #expect(view(.fileSave)?.reason == "No unsaved changes")
        #expect(view(.fileSave) { $0.editorFile = nil }?.reason == "Needs a file in the editor")
        #expect(view(.gitFileHistory)?.reason == "Needs a file from the repository")
        #expect(view(.gitGithubOpen)?.reason == "Needs a GitHub remote")
        #expect(view(.gitBisectGood)?.reason == "No bisect is running")
        #expect(view(.gitUndoLast) { $0.repository?.isBisecting = true }?.reason == "End the bisect first")
        #expect(view(.gitMerge) { $0.repository?.operation = .merge }?.reason == "Finish the current operation first")
        #expect(view(.windowSplitRight)?.reason == "Split editor is off in Settings")
        #expect(view(.windowSplitRight) { $0.groups.isEnabled = true }?.reason == "No tab is shown")
        let full = view(.windowSplitRight) { inputs in
            inputs.groups.isEnabled = true
            inputs.groups.count = 8
        }
        #expect(full?.reason == "No room for more than 8 groups")
    }

    @Test("says which diff the line actions need")
    func diffLines() {
        #expect(view(.gitLinesStage)?.reason == "Needs a diff from Changes")
        func diff(_ id: CommandId, _ lines: MenuInputs.DiffLines) -> CommandView? {
            view(id) { inputs in
                inputs.shownView = .diff
                inputs.diffLines = lines
            }
        }
        #expect(diff(.gitLinesStage, .staged)?.reason == "Needs an unstaged diff")
        #expect(diff(.gitLinesUnstage, .staged)?.isEnabled == true)
        #expect(diff(.gitLinesUnstage, .unstaged)?.reason == "Needs a staged diff")
    }
}
