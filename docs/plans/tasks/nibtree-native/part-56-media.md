# Part 56: Images, PDF and binary files

## Goal

Pictures and PDF files in a tab, and both versions of a picture in a diff.

Features finished here: `media-preview`, `diffs`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-55.md`.
- `library-gaps.md`: G25, G26.
- What it must do, in `docs/wiki/`: `usage/Image-and-PDF-Preview.md`,
  `developer/How-the-Image-and-PDF-Preview-Works.md`, `usage/Diffs.md`, `developer/How-Diffs-Work.md`.
- `src/lib/views/files/MediaPreview.svelte`, `mediaPreview.ts`, `previewScheme.ts`.
- `src/lib/diff/BinaryPreview.svelte`, `binaryPreview.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `respond` serves a file on disk or a version from git, only inside the open folders
  (`src-tauri/src/preview_scheme.rs`). It checks paths, so the native app must go through it.
- Commands it uses: `preview_stat`, and a native call around `preview_scheme::respond`.
- Components it is made of: `NMediaView`, `NMediaCompare`, `NImageCanvas`.
- CI (`ci.md`): C, K, F and W on every push of the draft, with R; then A and L (the library changes) and RM on macOS
  once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Add the native call, with the bytes handed over without JSON.
3. Close G25 and G26.
4. Build the preview tab and the picture diff. Add the scenes `media-image` and `diff-image`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: Rust: the native call refuses a path outside the folders. Swift: `MediaPreviewTests`, `BinaryPreviewTests`
  from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A file that only claims to be a
  picture; A picture of 100 megapixels; A moving GIF; An LFS file that is not fetched.
- Every job named under Known facts passes on the PR's last commit.
- G25, G26: closed in `library-gaps.md`, or each one's rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Zoom a picture and read a PDF.
- Do not tick README Status: the advisor does after the merge.
