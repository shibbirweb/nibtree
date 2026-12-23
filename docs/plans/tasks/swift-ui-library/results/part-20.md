# Part 20 results: Tree

- Done: `NTree`, the Swift twin of the web `Tree`, written but **not compiled**: no Swift job runs before part 58
  (D13). Every prop of the web component, with the same names and defaults. Also `NTreeModel.action` (`treeKey`),
  `NTreeDrop` (`logic/treeDrag.ts`), `NTreeDragger` (`logic/treeDragger.svelte.ts`), its story, twelve parity
  scenarios, `TreeTests` (9 tests and 4 of the drag), the harness case and a web adapter (JSON cannot hold the
  functions and snippets).
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - It is `NVirtualList` with `NTreeRow`s in one small layout. The keyboard and the rows' strong color go through the
    environment of `NListRegion` (tree role), so the rows needed no change.
  - `focus()`, `dragFromOutside`, `endOutsideDrag` and `cancelOutsideDrag` are on `NTreeControl` (`control(_:)`). Points
    are in the window's content, from its top left. Where the web returns a folder id, null or undefined, the end of an
    outside drag gives an `NTreeDropPlace?`: `.folder(id)`, `.top` or nil.
  - `onclick` gets the node only (read `NSEvent.modifierFlags`), `onkeydown` returns `.handled` to keep a key, and the
    two menu callbacks get the spot in the window.
  - The pointer's place is in its own observed object that only the ghost reads: a drag draws the tree again when its
    target or mode changes, not on every move.
  - Option is read every frame of a drag, so it switches to copy while the pointer rests. A drag starts at 4 points;
    the web needs a little more than 4.
  - Without a menu callback or a control there is no AppKit view over the tree, so a right click selects nothing. On
    the web it selects the row even then.
  - The adapter keeps `renaming` fixed: on the web a field that loses the focus ends the rename.
- Files:
  - In `ui/swift/Sources/NibtreeUI`: `Components/NTree.swift`, `Layout/NTreeInits.swift`, `Layout/NTreeLook.swift`,
    `Layout/NTreeDragger.swift` and `Logic/NTreeDrop.swift` (new); `Logic/NTreeModel.swift` (changed).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesTree.swift`, `Parity/Groups/ListsTree.swift` (new);
    `StoriesNavigationLists.swift`, `Parity/Groups/ListsNode.swift` (changed).
  - `ui/swift/parity/Tree.json`, `Tree.sizes.json` and `Tree.icons.json`,
    `ui/swift/Tests/NibtreeUITests/TreeTests.swift`, `ui/web/src/native/adapters/Tree.svelte`.
- Open questions:
  - The ghost is drawn over the tree and what follows it in its stack, but a clipping parent (a side panel) cuts it.
    Once `NWindowLayer` exists (part 23) it could move there. The advisor decides.
  - No scenario shows a drag, the strong selected color or a scrolled tree: the web doc lists no states, and
    `ImageRenderer` cannot draw a scroll view.
- For part 58, look first at:
  - `NTree.swift` in the compiler: the long modifier chains, and the closures handed to `NTreeDragHost`.
  - `tree-fills` and `tree-drop-root`: the tint and outline cover the whole tree, its padding included.
  - `tree-custom-icons`: rows without a detail still have an empty one, as on the web.
  - By hand in the story: a click with a slightly moving pointer still selects; Escape during a drag; a drag near the
    edges of the open 2,000 files; Option pressed and let go while the pointer rests; F2, then a drag inside the
    field selects its text; the selected row stays strong while the field has the keyboard.
- PR: #232 (draft, into `feat/GM-146-swift-ui-library`).
