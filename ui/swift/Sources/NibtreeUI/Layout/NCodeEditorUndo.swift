import NibtreeCode

/// The history of the text of live code editors, which all its views share.
extension NCodeEditorStore {
    /// Takes all edits that a view makes in `work` together, as one step to undo.
    func asOneStep<Result>(_ work: () -> Result) -> Result {
        endEdit()
        oneStep = .begins
        let result = work()
        endEdit()
        oneStep = nil
        history.close()
        return result
    }

    /// Takes the last step back in the view that asks for it. Only its caret goes where the edit was; for a step of the
    /// app, such as the clean-up of a save, it stays on its text.
    func undo(in view: NCodeEditorText) {
        endEdit()
        guard let step = history.undo() else {
            return
        }
        let swaps = step.swaps.reversed().map(\.reversed)
        let isOwn = step.view == ObjectIdentifier(view)
        let end = swaps.last.map { $0.place + $0.new.utf16.count } ?? 0
        go(swaps, in: view, carets: isOwn ? step.before : NCodeCarets(NCodeCaret(end)), isApps: step.view == nil)
    }

    func redo(in view: NCodeEditorText) {
        endEdit()
        guard let step = history.redo() else {
            return
        }
        go(step.swaps, in: view, carets: step.after ?? NCodeCarets(NCodeCaret(step.end)), isApps: step.view == nil)
    }

    private func go(_ swaps: [NCodeSwap], in view: NCodeEditorText, carets: NCodeCarets, isApps: Bool) {
        perform(swaps, in: isApps ? nil : view, carets: isApps ? nil : carets, isStep: false)
        if !isApps {
            view.showCaret()
        }
    }
}
