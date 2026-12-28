import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";
import { pairPictures } from "./pictures/pairs";
import { percent, reportPage, summaryTable } from "./pictures/report";
import { readScenes } from "./pictures/readScenes";
import { parseScene, type Scene } from "./pictures/scenes";
import { pictureAtRest } from "./pictures/settle";

const DATA = {
  demo: "messy",
  folder: "",
  width: 1400,
  height: 880,
  steps: [] as unknown[],
  waitFor: "atlas",
  missing: ["the <log>"],
};

function scene(steps: unknown[] = []): Scene {
  return parseScene("changes", { ...DATA, steps });
}

describe("scenes", () => {
  it("reads every step", () => {
    const steps = [
      { do: "openFolder", folder: "apps/web" },
      { do: "selectFile", repository: "", path: "src/a.ts", area: "staged" },
      { do: "resize", width: 960, height: 600 },
      { do: "fold", repository: "apps/api", group: "unstaged" },
      { do: "openFolders", folders: ["apps/web", "libs"] },
      { do: "activate", repository: "packages/ui" },
      { do: "openMenu", menu: "workspace" },
      { do: "openShortcuts" },
      { do: "pickRepository" },
      { do: "openWelcomePage", page: "learn" },
      { do: "searchProjects", text: "日本" },
      { do: "clickFile", path: "apps/web" },
      { do: "addFile", path: "apps/web/a.ts" },
      { do: "openFileMenu", path: "apps/web/a.ts", x: 900, y: 300 },
      { do: "chooseItem", label: "Rename..." },
      { do: "typeText", text: "b.ts" },
      { do: "openFiles", files: ["a.ts", "b.ts"], pinned: ["a.ts"], preview: "c.ts" },
      { do: "newFile" },
      { do: "editText", text: "a\nb" },
      { do: "split", direction: "down" },
      { do: "showCode", folds: [3], rows: 9 },
      { do: "find", text: "a+", regex: true, replacement: "b" },
      { do: "openPopup", popup: "fileSearch", text: "a" },
      { do: "openPopup", popup: "navigationBar", text: "" },
      { do: "notify", kind: "error", title: "Could not push", detail: "rejected", source: "web", minutesAgo: 2 },
      { do: "confirm", title: "Discard?", message: "Gone", confirmLabel: "Discard", danger: true },
      {
        do: "prompt",
        title: "New Tag",
        label: "Name",
        initial: "v1",
        confirmLabel: "Create",
        secondLabel: "Message",
        checkbox: "Push",
      },
    ];
    expect(scene(steps).steps).toEqual(steps);
    expect(scene([{ do: "fold", group: "clean" }]).steps).toEqual([{ do: "fold", repository: null, group: "clean" }]);
    expect(scene([{ do: "fold", repository: "apps/api" }]).steps).toEqual([
      { do: "fold", repository: "apps/api", group: null },
    ]);
  });

  it("fills in what a message leaves out, and refuses a kind nobody knows", () => {
    const told = { do: "notify", kind: "info", title: "Fetched" };
    expect(scene([told]).steps).toEqual([{ ...told, detail: null, source: null, minutesAgo: 0 }]);
    expect(() => scene([{ ...told, kind: "loud" }])).toThrow('has no "kind" called "loud"');
    expect(() => scene([{ do: "confirm", title: "a", message: "b", confirmLabel: "c", danger: 1 }])).toThrow(
      'needs true or false for "danger"',
    );
  });

  it("opens files without a pinned or a preview tab", () => {
    expect(scene([{ do: "openFiles", files: ["a.ts"] }]).steps).toEqual([
      { do: "openFiles", files: ["a.ts"], pinned: [], preview: null },
    ]);
    expect(() => scene([{ do: "openFiles", files: [1] }])).toThrow('needs only texts in "files"');
  });

  it("reads the settings, and none is an empty object", () => {
    const settings = { darkColorTheme: "dracula" };
    expect(parseScene("changes", { ...DATA, settings }).settings).toEqual(settings);
    expect(scene().settings).toEqual({});
  });

  it("is the welcome screen without a folder", () => {
    expect(parseScene("welcome", { ...DATA, folder: undefined }).folder).toBeNull();
    expect(scene().folder).toBe("");
    expect(() => scene([{ do: "openWelcomePage", page: "news" }])).toThrow('has no "page" called "news"');
  });

  it("closes the right side unless the scene's layout opens it", () => {
    expect(scene().state).toEqual({ explorerOpen: false });
    const layout = { explorerOpen: true, sidebarWidth: 900 };
    expect(parseScene("changes", { ...DATA, layout }).state).toEqual(layout);
  });

  it("names the scene and the step that is wrong", () => {
    expect(() => scene([{ do: "fly" }])).toThrow('Scene changes, step 1, has no step called "fly"');
    expect(() => scene([{ do: "fold", group: "other" }])).toThrow('has no "group" called "other"');
    expect(() => scene([{ do: "openMenu", menu: "branch" }])).toThrow('has no "menu" called "branch"');
    expect(() => scene([{ do: "openFolders", folders: [1] }])).toThrow("has no text folder");
    expect(() => scene([{ do: "openFolder", folder: "a", wait: 1 }])).toThrow("does not know wait");
    expect(() => parseScene("changes", { ...DATA, width: "wide" })).toThrow('needs a whole number "width"');
    expect(() => parseScene("changes", { ...DATA, waitFor: "" })).toThrow("waits for nothing");
    expect(() => parseScene("changes", null)).toThrow("Scene changes needs");
  });

  it("reads the scenes of the repository, a clean and a messy one among them", () => {
    const scenes = readScenes(join(fileURLToPath(new URL(".", import.meta.url)), "../scenes"));
    expect(scenes.map((one) => one.name)).toEqual(expect.arrayContaining(["changes-clean", "changes-messy"]));
  });
});

describe("pairs", () => {
  const both = ["changes-light.png", "changes-dark.png"];

  it("pairs light and dark of each scene", () => {
    const pairs = pairPictures([scene()], both, [...both, "notes.txt"]);
    expect(pairs.map((pair) => pair.fileName)).toEqual(both);
  });

  it("refuses a missing picture and one that no scene asked for", () => {
    expect(() => pairPictures([scene()], ["changes-light.png"], both)).toThrow(
      "the native app has no changes-dark.png",
    );
    expect(() => pairPictures([scene()], both, [])).toThrow("the current app has no changes-light.png");
    expect(() => pairPictures([scene()], both, [...both, "old-light.png"])).toThrow("no scene asks for old-light.png");
  });
});

describe("a screen at rest", () => {
  const waiting = { limitMs: 40, pauseMs: 1 };

  it("is one that loads nothing and looks the same twice", async () => {
    const loading = ["Opening atlas", null, null, null, null];
    const pictures = [1, 2, 2].map((value) => new Uint8Array([value]));
    const found = await pictureAtRest({
      unfinished: async () => loading.shift() ?? null,
      picture: async () => pictures.shift() ?? new Uint8Array(),
      limitMs: 5000,
      pauseMs: 1,
    });
    expect([...found]).toEqual([2]);
    expect(pictures).toEqual([]);
  });

  it("is an error when it never comes, with the reason", async () => {
    const still = new Uint8Array([1]);
    await expect(
      pictureAtRest({ unfinished: async () => "Reading changes 2 of 5", picture: async () => still, ...waiting }),
    ).rejects.toThrow("Reading changes 2 of 5");
    let count = 0;
    await expect(
      pictureAtRest({
        unfinished: async () => null,
        picture: async () => new Uint8Array([(count += 1) % 200, count >> 8]),
        ...waiting,
      }),
    ).rejects.toThrow("the picture still changes");
  });
});

describe("report", () => {
  const pair = pairPictures(
    [scene([{ do: "fold", group: "clean" }])],
    ["changes-light.png", "changes-dark.png"],
    ["changes-light.png", "changes-dark.png"],
  )[0];
  const match = { ratio: 0.98999, strict: 0.9, exact: 0.8, sameSize: true };

  it("never rounds a match up, and says when the sizes differ", () => {
    expect(percent(match)).toBe("98.99%");
    expect(percent({ ...match, ratio: 1 })).toBe("100.00%");
    expect(percent({ ...match, sameSize: false })).toBe("another size");
  });

  it("shows both pictures, the match, the steps and what is missing", () => {
    const page = reportPage([{ ...pair, match }]);
    for (const part of ["98.99%", "both/changes-light.png", "native/changes-light.png", "&lt;log&gt;", "clean"]) {
      expect(page).toContain(part);
    }
    expect(summaryTable([{ ...pair, match }])).toContain("| changes | light | 98.99% | to explain |");
    expect(summaryTable([{ ...pair, match: { ...match, ratio: 0.995 } }])).toContain("| 99.50% |  |");
  });
});
