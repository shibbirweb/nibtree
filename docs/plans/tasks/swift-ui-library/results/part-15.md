# Part 15 results: ListBox

- Done: `NListBox`, the Swift twin of the web `ListBox`, written but **not compiled**: no Swift job runs before part 58
  (D13). Same props as the web: `label`, `maxHeight`, `minHeight` and the children. Also its story, seven parity
  scenarios, `ListBoxTests` (6 tests), one more test in `RowTests` and the harness case. No web adapter: JSON holds its
  props.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The rows are one layout inside the border, cut by one clip shape at the rounded corners, over one canvas. They get
    a scroll view once they do not fit, and keep it, as in `NOptionList` and `NListRegion`.
  - `.list-box > :last-child { border-bottom: none }` is `NEndLine`, a layout value `NStack(line: .bottom)` and
    `NRow(line: true)` set. The box lays its last child out with the line just past its edge, where the clip cuts it.
    A row has its line inside a set height, so the box offers it a height no view has (`NEndLine.outside`) and the row
    answers with its height plus the line's point. Its content is then centered as in a row without a line.
  - `maxHeight` has every value the web type takes. The web doc names only none, small, medium and large; `xsmall` and
    `xlarge` are in the type (`Exclude<ViewHeight, "fill">`).
  - `NOptionListLook.drawBox` takes its fill color now, so both boxes share it.
  - Nothing was missing from `Logic/`.
- Files:
  - In `ui/swift/Sources/NibtreeUI`: `Components/NListBox.swift` and `Layout/NListBoxLook.swift` (new);
    `Components/NRow.swift`, `Components/NStack.swift`, `Layout/NRowLook.swift`, `Layout/NRowLayout.swift` and
    `Layout/NOptionListLook.swift` (changed).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesLayout.swift`, `Parity/Groups/ListsNode.swift`.
  - `ui/swift/parity/ListBox.json`, `ui/swift/Tests/NibtreeUITests/ListBoxTests.swift` and `RowTests.swift`.
- Open questions:
  - From reading the web CSS, not seen running: the box is a flex column and its rows may shrink, so past `maxHeight`
    the web should squash fixed-height rows (`Row`, `FileRow`) to their text's height before it scrolls. That looks
    like a web bug (Shelve, Rollback and Push dialogs with many rows). The Swift rows keep their height. The web fix
    would be `flex: none` on the children; the advisor decides.
  - Other views with a bottom line of their own (`NSettingRow`, `NNotice`, `NSectionTitle`) do not set `NEndLine`, so
    as a box's last child they would keep it. The app puts none of them in a list box.
  - No scenario overflows: `ImageRenderer` cannot draw a scroll view.
- For part 58, look first at:
  - The Row and Stack scenarios with a line, in speed: both now set one more layout value.
  - `list-box-commits` and `list-box-folders`: the last row's words sit half a point lower than with a line, and the
    selected rows are cut at the box's corners.
  - `list-box-empty`: the message is centered in the 118 points inside the border.
  - By hand in the story: add commits until the box scrolls at 160 points, then push all; the empty message shows
    centered again.
- PR: #227 (draft, into `feat/GM-146-swift-ui-library`).
