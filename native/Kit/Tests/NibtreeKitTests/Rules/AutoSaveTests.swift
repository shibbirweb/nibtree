import Testing

@testable import NibtreeKit

/// The cases of `autoSave.test.ts`.
@Suite("Auto save")
struct AutoSaveTests {
    private func isAllowed(
        _ mode: AutoSaveMode = .afterDelay, _ trigger: AutoSave.Trigger = .delay,
        _ change: (inout AutoSave) -> Void = { _ in }
    ) -> Bool {
        var check = AutoSave(mode: mode, trigger: trigger, isDirty: true, isEditable: true)
        change(&check)
        return check.isAllowed
    }

    @Test("saves on the trigger that belongs to the setting")
    func triggers() {
        #expect(isAllowed())
        #expect(!isAllowed(.afterDelay, .focus))
        #expect(isAllowed(.onFocusChange, .focus))
        #expect(!isAllowed(.onFocusChange, .delay))
        #expect(!isAllowed(.off, .delay))
        #expect(!isAllowed(.off, .focus))
    }

    @Test("never saves clean, unreadable, busy or conflicted files, or one that changed outside")
    func never() {
        #expect(!isAllowed { $0.isDirty = false })
        #expect(!isAllowed { $0.isEditable = false })
        #expect(!isAllowed { $0.isSaving = true })
        #expect(!isAllowed { $0.isConflicted = true })
        #expect(!isAllowed { $0.isInMergeTool = true })
        #expect(!isAllowed { $0.isChangedOutside = true })
    }
}
