# Part 1: Packages, CI and an empty window

## Goal

The two Swift packages, the workflow that compiles them on every part, and an app with an empty `NAppShell` window that
the owner can download. The Rust core comes in part 2.

## Read first

- `README.md` (rules), `ci.md`, `bridge.md` (last section).
- `.github/workflows/ci.yml` and `macos-app.yml`.
- `ui/swift/Package.swift`, `ui/swift/scripts/test.sh`, `ui/swift/Sources/NibtreeShowcase/ShowcaseApp.swift`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `ui/swift` is a package named `NibtreeUI` (tools 6.0, macOS 14). For a package used by path, SwiftPM takes the
  folder's name, so its products are asked for with `package: "swift"`.
- `NTypography.matchWebTextRendering()` must run before the first text is drawn (`ShowcaseApp.swift`).
- `ci.yml` skips jobs for one base branch by name, `feat/GM-146-swift-ui-library`, in the runner of `frontend` and the
  `if` of `rust`, `windows-rust`, `linux-rust`, `swift-ui` and `swift-parity`. `macos-app.yml`, `browser.yml`,
  `linux-packages.yml` and `windows-installer.yml` do it with `branches-ignore`. Part 58 of the library plan changes
  `ci.yml` too, so read it as it is on the plan branch.
- Unverified: that the Linux runner has Swift 6; if not, use the `swift:6.0` container.
- Unverified: opening the artifact as `ci.md` describes. This part tries what CI can (unzip, `codesign --verify`, a
  start).
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready. No job R: no Rust changes yet.

## Code

- `native/Kit/Package.swift`: package `NibtreeKit`, library `NibtreeKit`, tests `NibtreeKitTests`, tools 6.0,
  `platforms: [.macOS(.v14)]`, no dependencies.
- `native/Kit/Sources/NibtreeKit/AppInfo.swift`: `public enum AppInfo` with `name = "Nibtree Native"`, `bundleId =
  "io.github.shibbirweb.nibtree-native"`, `settingsFolderName = ".nibtree-native"`, and `version(in:)`, which reads
  `CFBundleShortVersionString` from an info dictionary, "0.0.0" without one. Foundation only.
- `native/App/Package.swift`: package `NibtreeNative`; library target `NibtreeScreens`, program `NibtreeNative`, tests
  `NibtreeScreensTests`; dependencies `../Kit` and `../../ui/swift`.
- `native/App/Sources/NibtreeScreens/MainScreen.swift`: `public struct MainScreen: View`, an `NAppShell` whose editor
  is an `NEmptyState(title: "Open a folder to start", variant: .area)`, under `.nibtreeTheme()`.
- `native/App/Sources/NibtreeScreens/MainWindow.swift`: `@MainActor public final class MainWindow`, an `NSWindow` of
  1400 x 880, at least 960 x 600, `.fullSizeContentView`, a clear title bar and an `NSHostingView` of `MainScreen`.
- `native/App/Sources/NibtreeNative/main.swift` and `AppDelegate.swift`: `NSApplication` by hand, not a SwiftUI `App`,
  since part 2 must run code before AppKit starts. A small menu: Quit, Close, Minimize. `--check` makes the window,
  prints `ok` and exits 0.
- `native/scripts/build-app.sh`: release build, `Nibtree Native.app` with an `Info.plist` (version from
  `src-tauri/Cargo.toml`, macOS 14, `src-tauri/icons/icon.icns`), `codesign --force --sign -`, then `ditto -c -k
  --keepParent` to `native/build/nibtree-native.zip`.
- `.github/workflows/native.yml`, name `Native app`: `on: pull_request` with
  `types: [opened, synchronize, reopened, ready_for_review]` and base the plan branch or `develop`, and
  `workflow_dispatch`. Concurrency as in `ci.yml`. Jobs C, K, A, L and R as in `ci.md`; A and L have
  `if: github.event.pull_request.draft == false`. RM and P come with the parts that need them first (2 and 5).
- `ci.yml`: the base branch tests become a `contains(fromJSON('[...]'), github.base_ref)` over the two names
  `feat/GM-146-swift-ui-library` and `feat/GM-216-nibtree-native`; the other four workflows get the plan branch,
  `feat/GM-216-nibtree-native`, in `branches-ignore`.
- `.gitignore`: `/native/*/.build` and `/native/build`.

## Steps

1. Set up the branch (`ci.md`, "How a part goes").
2. Write `native/Kit` with its test, then `native/App` with its window and test.
3. Write `build-app.sh`, `native.yml` and the changes in the other workflows.
4. Push a draft PR. Fix the Linux jobs. Check that no macOS job started.
5. Mark it ready. Fix job A until the build has no warning, the tests pass and the artifact is there.
6. In job A, unpack the zip in a new folder, verify its signature and start it with `--check`.
7. Push one test commit that breaks a line of Swift, see job A fail, and take it back with a new commit.
8. Write the download lines in `ci.md`, and `results/part-01.md` with each job's time and the free space for tests.

## Done when

- Tests: `AppInfoTests` (the version from a dictionary, and without one); `MainScreenTests` (the window has its least
  size and its content has a size, light and dark).
- Job A fails on a Swift error and on a warning (step 7), and does not run on a draft.
- The artifact unpacks to an app that answers `--check` with `ok`.
- A PR into the plan branch starts no Rust, browser, installer or package job when only `native/` changed.
- Every job named under Known facts passes on the PR's last commit.

## Review before ending

- Read the workflow once as a PR into `develop` would see it: everything of today still runs there.
- Compare the times in the results file with the run.
- Try by hand (in the results file, for the owner): download, open, move and close the empty window.
- Do not tick README Status: the advisor does after the merge.
