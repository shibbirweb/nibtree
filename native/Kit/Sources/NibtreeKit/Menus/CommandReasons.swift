extension CommandSpec {
    /// Why a command that is off cannot run, in a few words, from what the menu's state is worked out from
    /// (`disabledReason`).
    func reason(_ inputs: MenuInputs) -> String {
        if id.isEditorCommand {
            if !inputs.editor.isFocused {
                return "Needs a text editor"
            }
            return inputs.editor.isInText ? "The editor is read-only" : "Needs the cursor in the editor"
        }
        if id == .fileClearRecent {
            return "Nothing recent"
        }
        if inputs.folderCount == 0 {
            return "Open a folder first"
        }
        if let reason = fileReason(inputs) ?? groupReason(inputs) {
            return reason
        }
        if id.rawValue.hasPrefix("git.") {
            return gitReason(inputs)
        }
        return "Not available now"
    }

    private func fileReason(_ inputs: MenuInputs) -> String? {
        switch id {
        case .fileSave, .fileRevert:
            guard let file = inputs.editorFile else {
                return "Needs a file in the editor"
            }
            return file.isEditable ? "No unsaved changes" : "The file is read-only"
        case .fileCompareWithClipboard, .fileCompareWith, .fileLocalHistory, .gitGithubCreateGist:
            return "Needs a file in the editor"
        case .fileSaveAll: return "No unsaved changes"
        case .fileCloseTab, .windowPinTab: return "No tab is shown"
        case .fileReopenClosedTab: return "No closed tabs"
        case .viewMarkdownEditor, .viewMarkdownSplit, .viewMarkdownPreview: return "Needs a Markdown file"
        case .windowNextTab, .windowPreviousTab: return "No open tabs"
        default: return nil
        }
    }

    /// Only for the commands of the editor's groups.
    private func groupReason(_ inputs: MenuInputs) -> String? {
        let groups = inputs.groups
        let reason: String
        switch id {
        case .windowCloseGroup, .windowFocusNextGroup, .windowFocusPreviousGroup:
            reason = "The editor is not split"
        case .windowFocusLeftGroup:
            reason = groups.count > 1 ? "Already in the first group" : "The editor is not split"
        case .windowFocusRightGroup where groups.count > 1:
            reason = "Already in the second group"
        case .windowSplitRight, .windowSplitDown:
            let most = Self.mostGroups
            reason = groups.count >= most ? "No room for more than \(most) groups" : "No tab is shown"
        case .windowFocusRightGroup, .windowMoveTabToOtherGroup:
            reason = "No tab is shown"
        default:
            return nil
        }
        return groups.isEnabled ? reason : "Split editor is off in Settings"
    }

    /// `MAX_GROUPS` in `src/lib/stores/groupLayout.ts`.
    static let mostGroups = 8

    private func gitReason(_ inputs: MenuInputs) -> String {
        guard let repository = inputs.repository else {
            return "Needs a Git repository"
        }
        if repository.isBusy {
            return "Git is busy"
        }
        let name = id.rawValue
        if name.hasPrefix("git.file."), inputs.repositoryFile == nil {
            return "Needs a file from the repository"
        }
        if name.hasPrefix("git.lines.") {
            let lines = inputs.shownView == .diff ? inputs.diffLines : nil
            switch lines {
            case .staged: return "Needs an unstaged diff"
            case .unstaged: return "Needs a staged diff"
            case nil: return "Needs a diff from Changes"
            }
        }
        if name.hasPrefix("git.github."), !repository.isOnGitHub {
            return "Needs a GitHub remote"
        }
        if name.hasPrefix("git.bisect."), id != .gitBisectStart, !repository.isBisecting {
            return "No bisect is running"
        }
        if [.gitBisectStart, .gitUndoLast].contains(id), repository.isBisecting {
            return "End the bisect first"
        }
        if repository.operation != .none, ![.gitContinueOp, .gitAbortOp].contains(id) {
            return "Finish the current operation first"
        }
        return "Not available in this repository now"
    }
}
