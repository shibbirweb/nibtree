# Part 40 results: FormatToolbar

- Done: `NFormatToolbar`, the Swift twin of the web `FormatToolbar`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props as the web: `items` (a nil is the web's `null`, a divider), `label` and
  `onAction`. Also its story, 8 parity scenarios, `FormatToolbarTests` (8 tests) and the harness case.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - One canvas draws every tool. `NFormatToolbarPlan` (pure) places them line by line, as `flex-wrap: wrap` does.
  - The web's `element` is the tool's box in the window (`CGRect`): a menu tool's `NMenu` opens at its bottom left.
  - A click does not take the keyboard's focus, as the web's `mousedown` handler prevents it. With the focus, the
    toolbar is one Tab stop and the arrows move between the tools; on the web every tool is a Tab stop. The focused
    tool is drawn like a hovered one, as in `NMenuBar`.
  - A disabled tool keeps its tooltip, as the web's `title` does.
- Files:
  - In `ui/swift/Sources/NibtreeUI` (new): `Components/NFormatToolbar.swift`, `Layout/NFormatToolbarLook.swift`,
    `Logic/NFormatToolbarPlan.swift`.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesFormatToolbar.swift` and `Parity/Groups/EditorFormatToolbar.swift`
    (new); `StoriesNavigation.swift` and `Parity/Groups/EditorNode.swift` (changed).
  - `ui/swift/parity/FormatToolbar.json`, `ui/swift/Tests/NibtreeUITests/FormatToolbarTests.swift` (new).
- Open questions:
  - A toolbar narrower than one tool and its padding cuts the tool at its edge; the web lets it stick out.
  - The hover look has no scenario: the web doc lists no forced states for this component.
- For part 58, look first at:
  - `format-toolbar-wrapped` and `format-toolbar-narrow`: which tool starts each line, and dividers at a line's end.
  - `format-toolbar-app`: one line leaves half a point above the tools (2.5 from the top).
  - By hand in the story: press Bold and Heading, Tab to the toolbar and use the arrows, hover the disabled Table.
- CI: see the pull request; only the two frontend jobs run.
- PR: #253 (draft, into `feat/GM-146-swift-ui-library`).
