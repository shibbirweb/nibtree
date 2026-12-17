# Part 4 results: OptionList

- Done: `NOptionList` written (component, look and layout, `NOptionMove` keys), story, 3 parity scenarios, tests,
  web parity adapter, chapter lines. First push; CI pending.
- Left: wait for the Swift UI CI on the PR head and fix what this part broke.
- Decisions: none beyond the plan.
- Files: see the list below.
- Open questions: none yet.
- PR: pending.

## Files

- `ui/swift/Sources/NibtreeUI/Components/NOptionList.swift` (new)
- `ui/swift/Sources/NibtreeUI/Layout/NOptionListLook.swift` (new: look, rows and box layouts, drawing)
- `ui/swift/Sources/NibtreeUI/Logic/NOptionMove.swift` (new: port of `logic/optionMove.ts`)
- `ui/swift/Sources/NibtreeShowcase/Parity/Groups/ChromeNode.swift` (case `OptionList`)
- `ui/swift/Sources/NibtreeShowcase/StoriesChrome.swift` (story)
- `ui/swift/parity/OptionList.json` (3 scenarios)
- `ui/swift/Tests/NibtreeUITests/OptionListTests.swift` (suite `OptionListTests`)
- `ui/web/src/native/adapters/OptionList.svelte` (new, not in the Code section: the web side needs `optionKey` and
  the `option` snippet, which JSON cannot hold)
- `docs/wiki/developer/Swift-UI-Library.md`, `docs/wiki/developer/Swift-UI-Parity.md` (one line each)

## CI lines

Pending.
