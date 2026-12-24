# Swift UI speed

Every Swift component must draw faster than its web twin, and the parity gate checks it on every run (see
[Swift UI parity](Swift-UI-Parity.md)). This page explains where SwiftUI spends its time and what the components do
about it. How the gate times both sides, and what its own harness costs, is in [Swift UI bench](Swift-UI-Bench.md).

## Fewer views

SwiftUI's cost is mostly the number of views in its graph, so components keep it small:

- One `Layout` per stack that also does the padding.
- One canvas per text, and one per small component: `NKbd` is one layout and one canvas that draws the key cap and its
  text. A Chip draws a still status mark in its own canvas too; only a spinner is a view of its own.
- Colors cached per theme, and no environment reads in `NText` or `NStack` (a canvas reads the palette while drawing).
- Selectable text is drawn like other text and becomes SwiftUI's selectable `Text` once the pointer is over it: that
  `Text` cost twice the drawn one.
- A scroll view only when the content overflows.
- One clock for every live `NTime`, as on the web: a `TimelineView` each cost a lone time a fifth of its drawing.
- No `if` in a component's body for an option most uses leave off: each one cost a row of six `NStatusDot`s 3 to
  5 ms. An animation is the caller's modifier too: a running dot is `NStatusDot(...).nibtreePulse()`, so the
  dots that stay still pay neither the branch nor the pulse's state (8% on a row of dots).
- No layout when nothing shows it. A StatusLetter is one canvas in a fixed frame: a row stretches the web's span,
  but it draws nothing there, and dropping the layout made a row of letters 8% faster.
- One `accessibilityRepresentation` (a real `Toggle` for `NSwitch`) instead of five accessibility modifiers: 5%
  faster on a row of switches, and VoiceOver reads a switch.
- A control's words in the control's own canvas. `NCheckbox` with a plain label is one layout and one canvas that
  draws the box and the words; a stack, a box canvas and an `NText` took a column of six checkboxes from 100 ms to
  227 ms, where the web took 164.
- No tooltip view inside a component. A web `title` is SwiftUI's own `.help("...")`, added by the caller only when
  there is one: an empty `.help` cost as much as a whole `NMark`. When the tooltip is the component's own (an
  `NIconButton`'s name, a StatusIcon's label, a RefLabel's name), only a hover watch is built: while the pointer is
  over it, `NHoverHelp` gives the AppKit view under the pointer the text as its tooltip, and AppKit shows it. A
  `.help` on every mark cost a row of them a third of its time, and one made only while hovered still cost a row of
  ref labels a fifth.

- Fields at rest are drawings. An `NInput` or `NTextArea` is one canvas until it is clicked or typed into, then
  SwiftUI's own field until the focus leaves. A focus watch on every field cost a column of five more than the web's
  whole column, so the keyboard reaches a field with Tab and the first key it types starts editing.
- A list of texts is one canvas. A DescriptionList draws every label and value itself and turns its values into
  selectable text only once the pointer is over it, at half the web's time.
- Laid-out lines are shared. HighlightText and SectionTitle keep their Core Text lines by text, as `NTextEngine` does,
  which halved a list of highlighted names.

The frames go further. `NMergeStackFrame` is one layout and one canvas: `NMergeStackGeometry` works out every title
strip, pane and line once, the canvas draws them and the layout places the texts, editors and handles. There are no
stacks or `GeometryReader`s in it (a `GeometryReader` rebuilds its content on every layout and cost three times the
web's time). Handles draw nothing until pointed at, so a frame or split makes them the first time the pointer enters
it and keeps them, or at once when VoiceOver is on. On macOS a split view's divider is not in the Tab order, so the
handles are adjusted with VoiceOver's increment and decrement instead of the web's arrow keys.

## What each thing costs

Measured on GitHub's runner with 200 copies of a plain box (6.7 ms), one thing added at a time:

| Added | Cost in ms |
| --- | --- |
| A second canvas in the same layout | 1 |
| A hover, tap, key, `onChange` or accessibility modifier, a clip | 0.5 to 2 each |
| A layout inside a layout, with its canvas | 4 |
| An `if` in a body, one more `@State` | 2, 1 |
| `.focused($state)`, in any form | 8 |
| A text, a button | 10, 15 |
| `ScrollView`, `ViewThatFits` | 25, 46 |

So a container is one layout and one canvas, and puts its caller's views straight into that layout: a view is marked
with its slot (`layoutValue`), and the layout hands each slot's views (`subviews[range]`) to `NStackLayout`'s own
functions. The command palette, the dialog, the app shell and header, the tree and the rich editor's page work this
way. An empty command palette went from about 17 views to 4.

More rules came out of it:

- A component keeps everything in one `@State` struct (`Kept`), and asks once for all that few uses have.
- Rows of only words are one canvas for all of them (`NPickList`, `NDataTable`), and a click finds its row by height.
- Nothing listens for an app that did not ask: a split grid has a focus watch only with `onFocus`, a page that fits
  has no AppKit view for scrolling.

## Where the code lives

| File | What it does |
| --- | --- |
| `ui/swift/Sources/NibtreeUI/Components/` | One `N<Name>.swift` per component, each kept to few views |
| `ui/swift/Sources/NibtreeUI/Theme/NHoverHelp.swift` | A component's own tooltip, AppKit's while pointed at |
| `ui/swift/Sources/NibtreeUI/Layout/NMergeStackLayout.swift` | A merge frame's strips, panes and lines |

## Keeping this page in sync

Update it when a finding changes how components are built.

## CI for one component

GitHub has few macOS runners, and a job can wait hours for one. So a pull request into the Swift library's common branch (`feat/GM-146-swift-ui-library`), which holds one component, runs only the frontend checks on Linux and Windows. The Swift build, tests, match and speed, the Rust jobs, the app packages and the browser version are skipped there. They all run on the common branch's own pull request into `develop`, once the components are written, so nothing reaches `develop` without them. One branch is an exception: `feat/GM-215-swift-test-everything`, where the finished components are tested and fixed, runs the Swift jobs on every push.

A newer push to a pull request also cancels its older CI run. The rules are in `ci.yml` (`github.base_ref`) and in the other workflows (`branches-ignore`).
