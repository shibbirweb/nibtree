# Continuous integration

Continuous integration (CI) means that GitHub builds and tests every change before it is merged. This page says what runs, and how a change starts only the jobs it needs. Releases are in [Releases and CI](Releases-and-CI.md).

## Why we need it

Nibtree runs on three systems and has two apps, so a full check takes more than twenty jobs. macOS runners are few: a job can wait an hour for one. A change of one page of the docs must not wait for them.

## Only what changed

```mermaid
flowchart LR
  Change["pull request or push"] --> Changes["job Changes:<br/>scripts/ci-areas.ts"]
  Lists["scripts/ciAreas.ts:<br/>what each job reads"] --> Changes
  Changes -->|"its files changed"| Runs["the job runs"]
  Changes -->|"they did not"| Skipped["the job is skipped"]
```

`ci.yml`, `native.yml`, `browser.yml`, `browser-rehearsal.yml`, `macos-app.yml`, `windows-installer.yml` and `linux-packages.yml` start with a small Linux job, **Changes**. It compares the changed files with the lists in `scripts/ciAreas.ts`.

| Changed | What runs |
| --- | --- |
| docs | the Linux frontend job, with the wiki check |
| the page (`src`, `ui/web/src/lib`) | the frontend jobs and the app packages, and the Swift match for `ui/web` |
| `src-tauri` | the Rust jobs on three systems, the app packages and the native app |
| `ui/swift` | the Swift library, the native app and the Linux frontend job |
| `native` | the native app |
| `tauri.windows*.json` or `tauri.linux*.json` | the Rust jobs, the native app and the package of that system |

A run by hand, a release, and a change of the workflow itself or of the lists run everything.

**When a job starts to read a file outside its folder, add that file to its list** and to `scripts/ciAreas.test.ts`. A file that is missing there means a job that does not run.

## What `ci.yml` checks

- **Frontend:** `bun install --frozen-lockfile`, `bun scripts/version.ts check`, `bun scripts/file-icons.ts --check` (see [How file icons work](How-File-Icons-Work.md)), `bun run check`, `bun run test`, `bun run build` and, in the step "Wiki docs are complete", `bun scripts/build-wiki.ts --check`. It runs on Linux, as macOS runners are few.
- **Rust:** on `macos-latest`, builds the frontend first (`tauri::generate_context!` embeds it, so it must exist), then `cargo test --locked --workspace` and `cargo clippy --locked --workspace --all-targets -- -D warnings`.
- **Windows:** the same checks in `windows-frontend` and `windows-rust`, side by side on `windows-latest`; a failed check never skips the next. Both must pass ([Windows Support](Windows-Support.md)).
- **Linux:** the Rust checks in `linux-rust` on `ubuntu-22.04`, with the WebKitGTK libraries installed ([Linux Support](Linux-Support.md)).

`--frozen-lockfile` and `--locked` fail when `bun.lock` or `Cargo.lock` is out of date, so always commit them.

## Why it is built this way

**No `paths` in the workflows.** GitHub's own filter looks only at the first 300 changed files, so a big pull request could skip a job it needs. And a release waits for a CI run on its very commit of `develop`, so that run must always start, even when it has little to do.

**The first job is never skipped.** GitHub also skips the jobs far behind a skipped one. In `browser.yml` that would leave out the publishing of a release, so **Changes** runs there too and answers "everything".

**A push is compared with what was there before it.** One push can bring several commits, so the last one alone is not enough.

## Tests

`scripts/ciAreas.test.ts` checks which jobs a change starts, and the files that tests of another folder read.
