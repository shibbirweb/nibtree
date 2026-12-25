// The native app (native/Kit) has the menu bar, its states, the commands and the shortcuts list in Swift. Five files
// hold what they are on macOS; this test keeps them equal to the code here, and MenuCasesTests.swift does so for the
// Swift side. When something here changes, the test fails and prints the file as it has to be: put that in its place.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";
import { buildCommandSpecs } from "$lib/commands/registry";
import { type ShortcutSection, shortcutSections } from "$lib/help/shortcuts";
import { MENU_ACTIONS, type MenuMode } from "./menuIds";
import { type MenuEntry, menuSpec } from "./menuSpec";
import { type MenuInputs, menuState, type MenuState } from "./menuState";
import { GIT_CASES, WINDOW_CASES } from "./nativeCaseInputs";

const FOLDER = join(fileURLToPath(new URL(".", import.meta.url)), "../../../native/Kit/Tests/NibtreeKitTests/Fixtures");
const WIDTH = 118;

/** A list of texts as JSON, as many on a line as fit. */
function wrapped(texts: string[], indent: string): string {
  const lines: string[] = [];
  let line = "";
  for (const [index, text] of texts.entries()) {
    const next = JSON.stringify(text) + (index < texts.length - 1 ? "," : "");
    if (line !== "" && indent.length + line.length + 1 + next.length > WIDTH) {
      lines.push(line);
      line = next;
    } else {
      line = line === "" ? next : `${line} ${next}`;
    }
  }
  if (line !== "") {
    lines.push(line);
  }
  return lines.map((each) => indent + each).join("\n");
}

/** An object of lists of texts, wrapped. */
function lists(about: string, content: Record<string, string[]>): string {
  const parts = Object.entries(content).map(
    ([name, texts]) => `  ${JSON.stringify(name)}: [\n${wrapped(texts, "    ")}\n  ]`,
  );
  return `{\n  "about": ${JSON.stringify(about)},\n${parts.join(",\n")}\n}\n`;
}

function expectFile(name: string, wanted: string): void {
  let held = "";
  try {
    held = readFileSync(join(FOLDER, name), "utf8");
  } catch {
    // Not made yet.
  }
  if (held !== wanted) {
    console.log(wanted.replace(/^/gm, `${name}> `));
  }
  expect.soft(held === wanted, `${name} is out of date; what it has to be is printed above`).toBe(true);
}

function entryLines(entries: MenuEntry[], indent: string): string[] {
  const only = (visibleWith: string[] | undefined) => (visibleWith ? ` with ${visibleWith.join(", ")}` : "");
  return entries.flatMap((entry) => {
    switch (entry.kind) {
      case "action":
        return `${indent}${entry.text} | ${entry.action} | ${entry.accelerator ?? "-"}${entry.check ? " | check" : ""}`;
      case "native":
        return `${indent}* ${entry.item} | ${entry.text ?? "-"}`;
      case "separator":
        return `${indent}---${only(entry.visibleWith)}`;
      case "submenu":
        return [`${indent}> ${entry.text}${only(entry.visibleWith)}`, ...entryLines(entry.items, `${indent}  `)];
      case "recent":
        return [`${indent}>> ${entry.text}`, ...entryLines([entry.clear], `${indent}  `)];
    }
  });
}

function menuLines(mode: MenuMode): string[] {
  return menuSpec("macos", mode).flatMap((menu) => [
    `# ${menu.text}${menu.role ? ` | ${menu.role}` : ""}`,
    ...entryLines(menu.items, "  "),
  ]);
}

function sectionLines(sections: ShortcutSection[]): string[] {
  return sections.flatMap((section) => [
    `# ${section.title}`,
    ...section.rows.map((row) => `${row.label} | ${row.keys.join(" or ")} | ${row.context ?? "-"}`),
  ]);
}

/** "key=value" for each input, and "key.field=value" for the fields of an object. */
function inputTexts(inputs: MenuInputs): string[] {
  return Object.entries(inputs).flatMap(([key, value]) =>
    value !== null && typeof value === "object" && !Array.isArray(value)
      ? Object.entries(value).map(([field, held]) => `${key}.${field}=${JSON.stringify(held)}`)
      : `${key}=${JSON.stringify(value)}`,
  );
}

/** How each item is: "git.push: off, text Push...". */
function stateTexts(state: MenuState): string[] {
  return MENU_ACTIONS.map((action) => {
    const item = state[action];
    const parts = [
      item === undefined ? "same" : item.enabled ? "on" : "off",
      item?.checked ? "checked" : "",
      item?.visible === false ? "hidden" : "",
      item?.text === undefined ? "" : `text ${item.text}`,
    ];
    return `${action}: ${parts.filter(Boolean).join(", ")}`;
  });
}

/** The first case in full, of the others only what differs from it. */
function stateFile(cases: typeof WINDOW_CASES): string {
  const usual = new Set([...inputTexts(cases[0].inputs), ...stateTexts(menuState(cases[0].inputs))]);
  const parts = cases.map(({ what, inputs }, index) => {
    const differs = (text: string) => index === 0 || !usual.has(text);
    const given = wrapped(inputTexts(inputs).filter(differs), "      ");
    const items = wrapped(stateTexts(menuState(inputs)).filter(differs), "      ");
    return `    {"what": ${JSON.stringify(what)}, "inputs": [\n${given}\n    ], "items": [\n${items}\n    ]}`;
  });
  return `{\n  "cases": [\n${parts.join(",\n")}\n  ]\n}\n`;
}

describe("the native app's menu bar", () => {
  it("has the same items, words and keys", () => {
    expectFile(
      "menu-cases.json",
      lists("The menu bar on macOS: words | command | keys.", {
        app: menuLines("app"),
        mergeTool: menuLines("mergeTool"),
      }),
    );
  });

  it("has the same commands and shortcuts list", () => {
    const flags = (spec: ReturnType<typeof buildCommandSpecs>[number]) =>
      [
        spec.scope === "editor" ? "editor" : "",
        spec.checkable ? "check" : "",
        spec.needsWorkspace ? "workspace" : "",
        spec.inPalette ? "" : "no palette",
      ].filter(Boolean);
    expectFile(
      "command-cases.json",
      lists("The commands on macOS: id | menu: title | usual keys | kinds.", {
        commands: buildCommandSpecs(menuSpec("macos", "app")).map((spec) =>
          [spec.id, `${spec.category}: ${spec.title}`, spec.defaultShortcut ?? "-", ...flags(spec)].join(" | "),
        ),
      }),
    );
    const custom = { "git.push": "F5", "view.sidebar": null, "nav.goBack": "Ctrl+[", "terminal.new": null };
    expectFile(
      "shortcut-cases.json",
      lists("Help > Keyboard Shortcuts on macOS: label | keys | where.", {
        usual: sectionLines(shortcutSections("macos")),
        custom: sectionLines(shortcutSections("macos", custom)),
      }),
    );
  });

  it("has the same states", () => {
    expectFile("menu-state-cases.json", stateFile(WINDOW_CASES));
    expectFile("menu-git-cases.json", stateFile(GIT_CASES));
  });

  it("sees every item on and off in some case", () => {
    const states = [...WINDOW_CASES, ...GIT_CASES].map(({ inputs }) => menuState(inputs));
    const seen = (enabled: boolean) =>
      new Set(MENU_ACTIONS.filter((action) => states.some((state) => state[action]?.enabled === enabled)));
    const always = MENU_ACTIONS.filter((action) => states[0][action] === undefined);
    expect(MENU_ACTIONS.filter((action) => !seen(true).has(action))).toEqual(always);
    // These are always on, whatever the window shows.
    const neverOff = MENU_ACTIONS.filter((action) => !seen(false).has(action) && !always.includes(action));
    expect(neverOff).toEqual([
      "view.wordWrap",
      "view.stickyScroll",
      "view.minimap",
      "view.fileIconsOff",
      "view.fileIconsMinimal",
      "view.fileIconsMaterial",
      "view.detectIndentation",
      "view.doNotDisturb",
      "view.clearCache",
      "view.themeLight",
      "view.themeDark",
      "view.themeSystem",
      "git.clone",
      "help.mcpTools",
    ]);
  });
});
