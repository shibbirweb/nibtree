/// Whether a file saves itself now (`src/lib/editor/autoSave.ts`).
public struct AutoSave: Sendable {
    /// What asks for it: the pause after an edit is over, or the editor was left.
    public enum Trigger: Sendable {
        case delay, focus
    }

    public var mode: AutoSaveMode
    public var trigger: Trigger
    /// The editor has edits that are not on disk.
    public var isDirty: Bool
    /// A text that the editor can write: not binary, too large, gone or still on its way.
    public var isEditable: Bool
    public var isSaving = false
    /// Git lists the file as conflicted: half of a merge is never written behind someone's back.
    public var isConflicted = false
    public var isInMergeTool = false
    /// The file on disk is not the one the edits were made on: only a person may decide which one stays.
    public var isChangedOutside = false

    public var isAllowed: Bool {
        let isWanted =
            switch mode {
            case .off: false
            case .afterDelay: trigger == .delay
            case .onFocusChange: trigger == .focus
            }
        return isWanted && isDirty && isEditable && !isSaving && !isConflicted && !isInMergeTool && !isChangedOutside
    }
}
