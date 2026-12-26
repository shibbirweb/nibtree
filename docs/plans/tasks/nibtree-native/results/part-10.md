# Part 10 results: header, activity bars and panels

## Check list

"Rule" is a kit test (job K, on Linux), "same file" one whose cases the current app reads too (job F), "real" one on the
Rust core. "Window" is a test in job A and "library" one in job L: both run on macOS only, and this part did not wait
for
them. **Nothing in `native/App` or `ui/swift` was compiled yet, neither this part's code nor part 9's app.** "Scenes"
are
the current app's pictures (job S).

- [x] Icons move to a slot, to a place in it and inside it; every icon is there once, whatever moves: rule.
- [x] A saved layout with unknown, repeated and missing icons, and one that is none: same file.
- [x] A panel shows, hides and switches; it opens on its icon's side and goes along with it: rule, same file.
- [x] Every bar position with every panel, and from each to each other: rule.
- [ ] The same on the screen: not checked, only the places of `shell-icons-moved` will be drawn, in job A.
- [x] The words of the icon's menu, which lines are off, Reset Positions: rule. What they do to a window: window, not
  run.
- [x] Tooltips with their keys, custom ones too, badges, their colors and the dot: rule.
- [ ] Every icon's name is one of the library's: window, not run.
- [ ] Drag an icon inside a bar and to the other one, the line, an empty group, Escape: library, not run (the rules,
  with
  points given by the test). With the mouse: by hand.
- [ ] A right click on an icon opens its menu there: by hand.
- [ ] The View menu's items for the bars, the sidebar and Changes, with check marks: rule for the marks; window, not
  run.
- [x] A dragged edge is saved once, at its end: rule. Dragging it: by hand.
- [x] Sizes and places after a restart, read again from the file: real.
- [x] Two windows: open panels and sizes apart, the places of the icons in both: real.
- [x] The project's color is the current app's for the same project: same file.
- [ ] Rounded and flat, the color on and off, at once: window, not run. The current app's `shell-flat` and
  `shell-rounded`: scenes, `shell-flat` looked at in light.
- [ ] 960 x 600 with both panels at their widest: the editor keeps its width and the saved sizes stay: window, not run;
  the order in which they give way: library, since part 39 of the library plan. The current app's `shell-narrow`: looked
  at in dark.
- [ ] A long repository and branch name in the fuller header: scene `long-repository-name`, native side not drawn yet.
- [ ] The two buttons of an empty Changes panel in a narrow panel (G30): library, not run.
- [ ] Full screen, where the window buttons go away and the header moves left: by hand.

## Done

- `native/Kit/Sources/NibtreeKit/Rules/`: `ActivityLayout`, `SidePanels` (`PanelSlots`, and what `WindowState` does with
  them), `ActivityItems` (icons, tooltips, the menu, a panel's title and Hide), `ProjectTint` (`ProjectColor.of`, which
  part 13 uses for its tiles). `CommandId.words(after:_:)` makes a tooltip with keys.
- `activityLayout` is checked now and no longer in `later` of `state-cases.json`.
- `SettingsStore.adjust` changes the layout on the screen only, `keepLayout` saves it: for every edge that is dragged.
- `native/App`: `WindowActivityBar`, `PanelContent`, `HidePanelButton`; the header's Back, Forward, bar, theme and
  settings buttons; looks and color of `NAppShell`; four commands taken out of `CommandId.waiting`.
- `ui/swift`: G09, G11, G30 and the new G31 (`library-gaps.md`).
- Scenes `shell-flat`, `shell-rounded`, `shell-narrow`, `shell-icons-moved`, and the key `layout` for `state.json`. All
  scenes show the bars, the rounded look and the color now.

**For a part that brings a panel:** give it a case in `PanelContent`. For the Log and the terminal: `select` in
`WindowActivityBar`, and their fields of `ActivityInputs` in `MainScreen.activity`.

## Differences from the current app

- A click on the Log or the terminal does nothing: the library, as the web's, has no icon that is off.
- Panels but Changes are empty under their title. Back, Forward and Settings are off, the branch's button does nothing.
- An icon dropped in the few points between a bar's groups goes to the end of the top one; there, it stays.
- Words that `hideAt` takes out of a narrow bar are not read by VoiceOver; there, they are.
- With nothing open there are no bars, panels or buttons at the header's end, until the welcome screen (part 13).

## Left

- The current app's branch panel shows "No repository" without one (part 37).
- Changes' own actions in its title for a single repository (part 28) and the commit box layout (29).

## Decisions

- The bars share a drag through `NAppShell`, so each window has its own.
- The color's cases are in a file of their own, `tint-cases.json`, checked by `src/lib/stores/tintCases.test.ts`.

## Files

`native/Kit/Sources/NibtreeKit/{Rules,Settings,Stores,Menus}/`, `native/App/Sources/NibtreeScreens/`, `native/scenes/`,
`native/scripts/pictures/`, `ui/swift/Sources/NibtreeUI/` (`NActivityBar`, `NActivityDrag`, `NActivityBarPlan`,
`NNarrow`, `NWrapLayout`, `NStack`, `NAppShell`), `ui/swift/parity/`, `src/lib/stores/tintCases.test.ts`.

## By hand

- Drag the edge of each panel, also far too wide, then quit and start again: the sizes are back.
- Drag Changes to the right bar, to its bottom, and back; press Escape in the middle of a drag.
- Right-click an icon: Move to Right Top, then Reset Positions.
- Hide and show both bars with the header's buttons and with View > Left Activity Bar.
- Press the sun. Write `"roundedPanels": false` into `~/.nibtree-native/settings.json` while the app is closed.
- Full screen with Ctrl+Cmd+F: the header's left end moves to the edge.

## Open questions

- None.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51845318750 | first push, draft | K, S | K failed: 2 of 262 tests, both mistakes of the tests; S passed, 4 pictures looked at |
| 51845318753 | first push, draft | F, W | passed |

The runs of the last commit, and macOS, are on pull request 283.

Later (2026-12-26): the macOS jobs of its last commit passed, run 51846771759: the library with 736 tests and its
scenarios, and the app. Nothing had to be fixed. The lines "not run" above are from before.
