# Part 37: Branches and tags

## Goal

The branches panel with its tree, tracking, tags and every action of its menus.

Features finished here: `branches`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-36.md`.
- What it must do, in `docs/wiki/`: `usage/Branches-and-Tags.md`, `developer/How-Branches-and-Tags-Work.md`.
- `src/lib/views/Sidebar.svelte`, `src/lib/views/sidebar/`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `get_refs_snapshot`, `checkout_branch`, `checkout_remote_branch`, `create_branch`,
  `rename_branch`, `delete_branch`, `set_branch_upstream`, `unset_branch_upstream`, `update_branch`, `push_branch`,
  `create_tag`, `delete_tag`, `merge_branch`, `rebase_onto`.
- Components it is made of: `NTree`, `NSidebarRow`, `NMenu`, `NDialog`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the tree and what may be done with each kind.
3. Build the panel, its menus and the name dialogs with their checks.
4. Add the scene `branches-messy`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.
6. Add `branches` to the panels of the MCP tool `show_panel`.

## Done when

- Tests: `BranchTreeTests` from `tree.test.ts`; each action on the messy demo, compared with git.
- Edge cases tried on the messy demo, each marked checked or not in the results file: 500 branches; names with slashes
  and 80 characters; A detached HEAD; Checkout with changes in the way; Deleting a branch that is not merged.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Create, rename, delete and undo.
- Do not tick README Status: the advisor does after the merge.
