// The native app (native/Kit) reads the same settings files in Swift. Two files hold the defaults and what is read from
// a file for both apps; this test keeps them equal to settingsData.ts, and SettingsDataTests.swift does so for the
// Swift side. A key added here fails until the files, and so the native app, have it too.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";
import { THEME_INDEX } from "@nibtree/ui/themes/themeIndex";
import { defaultPreferences, parsePreferences, parseState, stateToJson } from "./settingsData";
import * as settingsData from "./settingsData";

type Json = Record<string, unknown>;

interface CaseFile {
  /** Keys the native app does not check yet: it keeps them as they are in the file. */
  later: string[];
  defaults: Json;
  /** `reads` holds what differs from the defaults, `unknown` the keys a save gives back. */
  cases: { what: string; file: unknown; reads: Json; unknown?: Json }[];
}

interface SettingsCaseFile extends CaseFile {
  words: Record<string, string[]>;
  themes: Record<string, string[]>;
}

function readCases<File extends CaseFile>(name: string): File {
  const here = fileURLToPath(new URL(".", import.meta.url));
  const folder = join(here, "../../../native/Kit/Tests/NibtreeKitTests/Fixtures");
  return JSON.parse(readFileSync(join(folder, name), "utf8")) as File;
}

const settings = readCases<SettingsCaseFile>("settings-cases.json");
const state = readCases<CaseFile>("state-cases.json");

function without(value: object, keys: string[]): Json {
  return Object.fromEntries(Object.entries(value).filter(([key]) => !keys.includes(key)));
}

/** The keys of `value` that differ from `usual`. */
function changed(value: Json, usual: Json): Json {
  return Object.fromEntries(
    Object.entries(value).filter(([key, held]) => JSON.stringify(held) !== JSON.stringify(usual[key])),
  );
}

describe("settings-cases.json", () => {
  it("has every key with its default", () => {
    expect(settings.defaults).toEqual(without(defaultPreferences, settings.later));
    expect(Object.keys(defaultPreferences)).toEqual(expect.arrayContaining(settings.later));
  });

  it.each(settings.cases)("reads $what", ({ file, reads, unknown }) => {
    const { preferences, extra } = parsePreferences(file);
    expect(changed(without(preferences, settings.later), settings.defaults)).toEqual(reads);
    expect(extra).toEqual(unknown ?? {});
  });

  it("has every word a key may hold", () => {
    for (const [key, words] of Object.entries(settings.words)) {
      const read = words.map((word) => (parsePreferences({ [key]: word }).preferences as unknown as Json)[key]);
      expect(read, key).toEqual(words);
    }
    // The lists the Settings dialog offers, so a new choice is noticed.
    const choices = {
      fileIcons: settingsData.FILE_ICON_CHOICES,
      fileToolbar: settingsData.FILE_TOOLBAR_CHOICES,
      renderWhitespace: settingsData.RENDER_WHITESPACE_CHOICES,
      editorCursorStyle: settingsData.EDITOR_CURSOR_STYLE_CHOICES,
      editorCursorBlinking: settingsData.EDITOR_CURSOR_BLINKING_CHOICES,
      diffLayout: settingsData.DIFF_LAYOUT_CHOICES,
      changesDiffPanes: settingsData.DIFF_PANES_CHOICES,
      mergeDiffPanes: settingsData.DIFF_PANES_CHOICES,
      mergeLayout: settingsData.MERGE_LAYOUT_CHOICES,
      commitBoxLayout: settingsData.COMMIT_BOX_LAYOUT_CHOICES,
    };
    for (const [key, offered] of Object.entries(choices)) {
      expect(new Set(settings.words[key]), key).toEqual(new Set(offered.map((choice) => choice.value)));
    }
    const lists: Record<string, readonly string[]> = {
      autoSave: settingsData.AUTO_SAVE_MODES,
      updateMethod: settingsData.UPDATE_METHODS,
      commitGpgSign: settingsData.COMMIT_GPG_SIGNS,
      terminalFontWeight: settingsData.TERMINAL_FONT_WEIGHTS,
      terminalFontWeightBold: settingsData.TERMINAL_FONT_WEIGHTS,
      terminalCursorStyle: settingsData.TERMINAL_CURSOR_STYLES,
      markdownViewMode: settingsData.MARKDOWN_VIEW_MODES,
      aiPermissionMode: settingsData.AI_PERMISSION_MODES,
      aiUsagePosition: settingsData.AI_USAGE_POSITIONS,
      computerAwakeMode: settingsData.COMPUTER_AWAKE_MODES,
    };
    for (const [key, words] of Object.entries(lists)) {
      expect(new Set(settings.words[key]), key).toEqual(new Set(words));
    }
  });

  it("changes every key in some case", () => {
    const tried = new Set([
      ...settings.cases.flatMap(({ reads }) => Object.keys(reads)),
      ...Object.keys(settings.words),
    ]);
    expect(Object.keys(settings.defaults).filter((key) => !tried.has(key))).toEqual([]);
  });

  it("has every color theme", () => {
    const themes: Record<string, string[]> = {};
    for (const theme of THEME_INDEX) {
      (themes[theme.kind] ??= []).push(theme.id);
    }
    expect(settings.themes).toEqual(themes);
  });
});

describe("state-cases.json", () => {
  const read = (file: unknown) => {
    const parsed = parseState(file);
    return { value: without(stateToJson(parsed.state, {}), state.later), extra: parsed.extra };
  };

  it("has every key with its default", () => {
    expect(state.defaults).toEqual(read({}).value);
  });

  it.each(state.cases)("reads $what", ({ file, reads, unknown }) => {
    const { value, extra } = read(file);
    expect(changed(value, state.defaults)).toEqual(reads);
    expect(extra).toEqual(unknown ?? {});
  });

  it("changes every key in some case", () => {
    const tried = new Set(state.cases.flatMap(({ reads }) => Object.keys(reads)));
    expect(Object.keys(state.defaults).filter((key) => !tried.has(key))).toEqual([]);
  });
});
