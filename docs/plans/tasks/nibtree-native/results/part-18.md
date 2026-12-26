# Part 18 results: split editor and sleeping tabs

## Check list

"Kit" is a test of `native/Kit` on a core and a disk that the test plays (job K, Linux). "Window" is a test with a real
window in `native/App`, "library" one of `ui/swift`, "scene" a picture of the native app: these three run on macOS only.

- [ ] Split Right, Split Down and a split of a split, from the Window menu and from a tab's menu.
- [ ] Move Tab to Next Group, also with one group, and its name in the tab menu.
- [ ] Focus First, Second, Next and Previous Group; Cmd+2 with one group splits.
- [ ] Close Group, with and without unsaved text; the last tab of a group closes the group.
- [ ] The same file in two groups: typed in turn, saved once, undone, changed on disk.
- [ ] Drag a line between groups, double click it; the smallest window with 8 groups.
- [ ] The groups come back with the folder; a broken layout; files that are gone.
- [ ] Split editor off, with an unsaved text in the second group.
- [ ] Open to the Side.
- [ ] A hidden tab sleeps and comes back at its place; one with edits never sleeps.
- [ ] Every screen: light and dark, long names, many tabs, two repositories, non-ASCII names.
