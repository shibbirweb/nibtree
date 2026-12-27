/// Writing a file (`src/lib/views/files/fileSave.svelte.ts`).
extension FileStore {
    private enum Disk {
        /// As the editor knows it.
        case same
        case changed, gone
    }

    /// Writes the editor's text; true when it is on disk. `isQuiet` says nothing when it went well, as Save All says it
    /// once for all files. `isAuto` is a save nobody asked for: it asks nothing, and tidies no line with a caret.
    @discardableResult
    public func save(isQuiet: Bool = false, isAuto: Bool = false) async -> Bool {
        // One that still writes: this one follows it with the newest text.
        repeat {
            guard await SaveQueue.whenIdle({ isSaving }) else {
                host.tell(.error, "Save failed", "The last save of \(name) did not end yet.")
                return false
            }
        } while isSaving
        await start().value
        guard !isClosed, isEditable, !isSaving, let text = editor.text, let folder = host.folder(of: path) else {
            return false
        }
        isSaving = true
        // A read under way may have the text from before this save.
        reads += 1
        let isSaved = await write(text, in: folder, isQuiet: isQuiet, isAuto: isAuto)
        isSaving = false
        reads += 1
        let asked = askedMeanwhile
        askedMeanwhile = nil
        if isSaved, let asked {
            Task {
                await autoSave(asked)
            }
        }
        if isStale {
            Task {
                await refresh()
            }
        }
        return isSaved
    }

    private func write(_ text: any EditorText, in folder: String, isQuiet: Bool, isAuto: Bool) async -> Bool {
        let writtenPath = path
        let filePath = WorkspacePaths.relative(to: folder, writtenPath)
        switch await look(at: filePath, in: folder, text) {
        case .same: break
        case .gone:
            outside = .deleted
            if isAuto {
                return false
            }
        case .changed:
            outside = .changed
            guard !isAuto, await host.dialogs.confirm(overwriteQuestion) else {
                return false
            }
        }
        // Its tab may have closed meanwhile, or the file may have another name.
        guard !isClosed, WorkspacePaths.isSame(path, writtenPath) else {
            return false
        }
        tidy(text, isAuto: isAuto)
        let written = text.text
        do {
            version = try await host.workspace.client.writeWorktreeFile(
                repoPath: folder, filePath: filePath, content: written, eol: details?.eol ?? .lf)
        } catch {
            host.tell(.error, "Save failed", WorkspaceStore.message(error))
            return false
        }
        diskText = written
        (otherBase, outside) = (nil, nil)
        // What was typed while it was written is still unsaved, and was edited from what is on disk now.
        updateDirty()
        if isDirty, !isClosed {
            keep()
        }
        if !isQuiet {
            host.tell(.success, "Saved \(name)")
        }
        host.workspace.filesWritten([writtenPath])
        return true
    }

    /// Whether the file is still the one that the edits were made on.
    private func look(at filePath: String, in folder: String, _ text: any EditorText) async -> Disk {
        do {
            let now = try await host.workspace.client.readWorktreeFile(
                repoPath: folder, filePath: filePath, knownVersion: version)
            if now.unchanged {
                return otherBase == nil ? .same : .changed
            }
            let content = EditorLines.normalized(now.content)
            guard !now.binary, !now.tooLarge,
                isBase(content) || text.isSame(as: content)
            else {
                return .changed
            }
            // Only its time or its line ends are others.
            details = Details(now)
            return .same
        } catch {
            // Anything else the write says itself.
            return Self.isMissing(error) ? .gone : .same
        }
    }

    private var overwriteQuestion: ConfirmQuestion {
        ConfirmQuestion(
            title: "File Changed on Disk",
            message: "\(name) was changed outside Nibtree since you opened it. "
                + "Overwrite it with the text in the editor?",
            confirmLabel: "Overwrite", isDanger: true)
    }

    /// Settings > Editor > Saving, as one step to undo.
    private func tidy(_ text: any EditorText, isAuto: Bool) {
        let preferences = host.settings.preferences
        var cleanup = SaveCleanup()
        cleanup.trimsTrailingWhitespace = preferences[Preferences.trimTrailingWhitespace]
        cleanup.insertsFinalNewline = preferences[Preferences.insertFinalNewline]
        cleanup.trimsFinalNewlines = preferences[Preferences.trimFinalNewlines]
        cleanup.isMarkdown = FileLanguage.isMarkdown(path)
        cleanup.keptLines = isAuto ? editor.caretLines : []
        guard !cleanup.isOff else {
            return
        }
        let changes = cleanup.changes(in: text.text)
        if !changes.isEmpty {
            text.apply(changes)
        }
    }

    // MARK: Auto save

    /// After a pause in typing, or when the editor is left: for another tab, another part of the window or another app.
    func autoSave(_ trigger: AutoSave.Trigger) async {
        autoSaving?.cancel()
        guard !isSaving else {
            // What was typed since that save began would wait for the next time the editor is left.
            askedMeanwhile = trigger
            return
        }
        let check = AutoSave(
            mode: host.settings.preferences[Preferences.autoSave], trigger: trigger, isDirty: isDirty,
            isEditable: isEditable, isConflicted: host.workspace.tone(of: path) == .conflict,
            isChangedOutside: outside != nil)
        guard !isClosed, check.isAllowed else {
            return
        }
        if await save(isQuiet: true, isAuto: true), isDirty {
            scheduleAutoSave()
        }
    }

    func scheduleAutoSave() {
        autoSaving?.cancel()
        let preferences = host.settings.preferences
        guard preferences[Preferences.autoSave] == .afterDelay else {
            return
        }
        let delay = Duration.milliseconds(preferences[Preferences.autoSaveDelayMs])
        autoSaving = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self else {
                return
            }
            // From here on it goes to its end: another key only begins a new wait.
            autoSaving = nil
            await autoSave(.delay)
        }
    }
}
