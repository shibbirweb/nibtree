import { describe, expect, it } from "vitest";
import { type AreaName, touchedAreas } from "./ciAreas";

const CI = ".github/workflows/ci.yml";

function touched(...changedFiles: string[]): AreaName[] {
  const areas = touchedAreas(changedFiles, CI);
  return (Object.keys(areas) as AreaName[]).filter((name) => areas[name]).sort();
}

const PACKAGES: AreaName[] = ["browser", "linuxPackages", "macosApp", "windowsInstaller"];

describe("touchedAreas", () => {
  it("runs nothing for the plans and the issue forms", () => {
    expect(touched("docs/plans/tasks/nibtree-native/results/part-20.md", ".github/ISSUE_TEMPLATE/bug.yml")).toEqual([]);
  });

  it("checks the words of the docs once, on Linux", () => {
    expect(touched("docs/wiki/usage/Settings.md")).toEqual(["frontend"]);
    expect(touched("README.md")).toEqual(["frontend"]);
  });

  it("runs only the native jobs for the native app", () => {
    expect(touched("native/App/Sources/NibtreeScreens/FileView.swift")).toEqual(["nativeApp"]);
    expect(touched("native/Kit/Sources/NibtreeKit/Rules/LineTarget.swift")).toEqual(["nativeApp", "nativeKit"]);
  });

  it("runs no Rust and no package for the Swift library", () => {
    const areas = touched("ui/swift/Sources/NibtreeUI/Components/NButton.swift");
    expect(areas).toEqual(["frontend", "nativeApp", "swiftLibrary", "swiftParity"]);
    expect(touched("ui/swift/Sources/NibtreeCode/NCodeEdits.swift")).toContain("code");
    expect(touched("ui/swift/scripts/code-words.ts")).toContain("code");
    expect(touched("src/lib/editor/wordCompletion.ts")).toContain("code");
  });

  it("runs the frontend and the packages, but no Rust tests, for the page", () => {
    expect(touched("src/lib/views/StatusBar.svelte")).toEqual(
      [...PACKAGES, "frontend", "scenes", "windowsFrontend"].sort(),
    );
    expect(touched("src/lib/stores/tabs.test.ts")).not.toContain("macosApp");
  });

  it("runs what links the core for a change of Rust", () => {
    expect(touched("src-tauri/src/git/status.rs")).toEqual([...PACKAGES, "nativeApp", "nativeKit", "rust"].sort());
    expect(touched("src-tauri/native/src/lib.rs")).toEqual(["nativeApp", "nativeKit", "rust"]);
  });

  it("builds only the platform whose settings changed", () => {
    expect(touched("src-tauri/tauri.windows.conf.json").filter((name) => PACKAGES.includes(name))).toEqual([
      "windowsInstaller",
    ]);
    expect(touched("src-tauri/tauri.linux.conf.json").filter((name) => PACKAGES.includes(name))).toEqual([
      "linuxPackages",
    ]);
  });

  it("knows the files that tests of another folder read", () => {
    expect(touched("src/lib/views/files/nameRules.cases.json")).toContain("rust");
    expect(touched("native/Kit/Sources/CNibtree/include/nibtree.h")).toContain("rust");
    expect(touched("scripts/make-conflict-repo.sh")).toContain("rust");
    expect(touched("native/Kit/Tests/NibtreeKitTests/Fixtures/tint-cases.json")).toContain("frontend");
    expect(touched("src-tauri/Cargo.toml")).toContain("frontend");
    expect(touched("bun.lock")).toEqual(expect.arrayContaining(["code", "swiftParity"]));
  });

  it("runs everything when nothing is known, or when the workflow or this list changed", () => {
    for (const files of [null, [CI], ["scripts/ciAreas.ts"]]) {
      expect(Object.values(touchedAreas(files, CI)).every(Boolean)).toBe(true);
    }
    expect(touched(".github/workflows/wiki.yml")).toEqual([]);
  });
});
