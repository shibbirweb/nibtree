import { describe, expect, it } from "vitest";
import { touchedLibrary } from "./swiftTouched";

const components = ["Tab", "TabStrip", "Tabs", "Text"];
const scenarioFiles = [
  { fileName: "TabStrip.json", scenarioIds: ["tab-strip"] },
  { fileName: "TabStrip.wide.json", scenarioIds: ["tab-strip-wide"] },
  { fileName: "Tabs.json", scenarioIds: ["tabs"] },
  { fileName: "Text.json", scenarioIds: ["text"] },
];

describe("the library scenarios a change touches", () => {
  it("takes every scenario of a changed component", () => {
    const changedFiles = ["ui/swift/Sources/NibtreeUI/Components/NTabStrip.swift"];
    expect(touchedLibrary(changedFiles, components, scenarioFiles)).toEqual({
      scenarioIds: ["tab-strip", "tab-strip-wide"],
      sharedFiles: [],
    });
  });

  it("gives a helper file to the longest component name it starts with", () => {
    const changedFiles = ["ui/swift/Sources/NibtreeUI/Layout/NTabStripParts.swift"];
    expect(touchedLibrary(changedFiles, components, scenarioFiles).scenarioIds).toContain("tab-strip");
    const tabsFile = ["ui/swift/Sources/NibtreeUI/Layout/NTabsLook.swift"];
    expect(touchedLibrary(tabsFile, components, scenarioFiles).scenarioIds).toEqual(["tabs"]);
  });

  it("follows a changed scenario file", () => {
    const changedFiles = ["ui/swift/parity/Text.json"];
    expect(touchedLibrary(changedFiles, components, scenarioFiles).scenarioIds).toEqual(["text"]);
  });

  it("names shared files and leaves out everything outside the library", () => {
    const shared = [
      "ui/swift/Sources/NibtreeUI/Theme/Palette.swift",
      "ui/swift/Sources/NibtreeTokens/GMTextTokens.swift",
    ];
    const changedFiles = [...shared, "native/Kit/Package.swift", "ui/swift/Tests/NibtreeUITests/TextTests.swift"];
    expect(touchedLibrary(changedFiles, components, scenarioFiles)).toEqual({ scenarioIds: [], sharedFiles: shared });
  });
});
