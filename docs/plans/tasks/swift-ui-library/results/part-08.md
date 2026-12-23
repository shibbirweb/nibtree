# Part 8 results: CodeBlock

- Done: `NCodeBlock`, the Swift twin of the web `CodeBlock`, written but **not compiled**: no Swift job runs before
  part 58 (D13). One canvas draws the box and the text at rest, laid out with Core Text. It becomes selectable text
  once the pointer is over it, and a scroll view once the text does not fit. Also its story, five parity scenarios,
  `CodeBlockTests` (8 tests) and the harness case. No web adapter was needed.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The scroll view comes from a flag its layout sets, as in `NOptionList` (it reuses `NOptionListOverflow`), not
    from `ViewThatFits`: part 4 measured that as too slow for a small component.
  - Tabs are filled in with spaces (4 for `preview`, 8 for the rest, as CSS does), since SwiftUI's `Text` has no tab
    size. Copied text has those spaces too.
  - `NCodeHeight` (`none`, `small`, `medium`, `large`) is a type of its own next to `NCodeBlock`, like the web's
    shared `CodeHeight`, so CodeView can use it.
- Files (under `ui/swift`): `Sources/NibtreeUI/Components/NCodeBlock.swift`,
  `Sources/NibtreeUI/Layout/NCodeBlockLook.swift` (sizes, colors, drawing),
  `Sources/NibtreeUI/Layout/NCodeBlockLayout.swift` (canvas, box and page layouts, selectable text),
  `Sources/NibtreeUI/Logic/NCodeLines.swift`, `Sources/NibtreeShowcase/Parity/Groups/EditorNode.swift`,
  `Sources/NibtreeShowcase/StoriesNavigation.swift`, `parity/CodeBlock.json`,
  `Tests/NibtreeUITests/CodeBlockTests.swift`.
- Open questions:
  - No scenario shows a block that scrolls: `ImageRenderer` cannot draw a scroll view. `code-block-heights` sets every
    height with text that fits; the tests cover when it scrolls.
  - The web's scroll bars take room beside the text; macOS's lie over it.
  - A very long output without `maxHeight` is one tall canvas. Try a few thousand lines (the Git Console) in part 58.
  - `NTextEngine` breaks a line after `/` where WebKit does not (part 3), so a wrapped path can differ. The scenarios
    avoid it.
- For part 58, look first at:
  - `code-block-wraps`: the line breaks, above all the long value that breaks inside a word.
  - Speed of `code-block-empty` and `code-block-heights`: the web draws one `<pre>` per block, so the margin is small.
    If they lose, the two `@State`s and the hover watch in `NCodeBlock` are the first cost to cut.
  - By hand: the words must not move when the pointer enters a block, and `maxHeight: .small` must scroll from the top.
- PR: #221 (draft, into `feat/GM-146-swift-ui-library`).
