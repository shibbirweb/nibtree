// The screens that are drawn with both apps: native/scenes/<name>.json. The native app reads the same files in
// native/Kit/Sources/NibtreeKit/Rules/PictureScene.swift: a word added here is added there too.
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

export const THEMES = ["light", "dark"] as const;
export type Theme = (typeof THEMES)[number];

const DEMOS = ["clean", "messy"] as const;
const AREAS = ["staged", "unstaged"] as const;
const MENUS = ["workspace", "repository"] as const;
const GROUPS = ["clean", "conflicts", "staged", "unstaged"] as const;
const KINDS = ["info", "success", "warning", "error"] as const;
const WELCOME_PAGES = ["projects", "customize", "learn"] as const;

type Area = (typeof AREAS)[number];
export type HeaderMenu = (typeof MENUS)[number];
export type FoldGroup = (typeof GROUPS)[number];
export type WelcomePage = (typeof WELCOME_PAGES)[number];

/** What is done before the picture. A repository is named by its path in the open folder. */
export type SceneStep =
  | { do: "openFolder"; folder: string }
  /** Several folders as one workspace. */
  | { do: "openFolders"; folders: string[] }
  | { do: "activate"; repository: string }
  /** A menu of the header, which stays open in the picture. */
  | { do: "openMenu"; menu: HeaderMenu }
  /** Help > Keyboard Shortcuts, which stays open in the picture. */
  | { do: "openShortcuts" }
  | { do: "selectFile"; repository: string; path: string; area: Area }
  /** `group` alone is `clean`, the repositories without changes; `repository` alone is all of it. */
  | { do: "fold"; repository: string | null; group: FoldGroup | null }
  | { do: "resize"; width: number; height: number }
  | NotifyStep
  | ConfirmStep
  | PromptStep
  /** The status bar's list of repositories, which stays open in the picture. */
  | { do: "pickRepository" }
  /** A page of the welcome screen. */
  | { do: "openWelcomePage"; page: WelcomePage }
  /** A text in the welcome screen's search field. */
  | { do: "searchProjects"; text: string }
  /** A click on a row of the Files panel, by its path in the demo. */
  | { do: "clickFile"; path: string }
  /** The same with Cmd: one more row is selected. */
  | { do: "addFile"; path: string }
  /** A right click on such a row, with the menu at a point of the window. It stays open. */
  | { do: "openFileMenu"; path: string; x: number; y: number }
  /** An item of the menu that a right click opened, by its words. */
  | { do: "chooseItem"; label: string }
  /** A text in the question that is open, in place of what it holds. */
  | { do: "typeText"; text: string }
  | OpenFilesStep;

/** Tabs of files, by their paths in the demo. */
export interface OpenFilesStep {
  do: "openFiles";
  /** Each in a tab that stays, in this order. */
  files: string[];
  /** Pinned then. */
  pinned: string[];
  /** Opened last with a single click, so in the preview tab, which shows. */
  preview: string | null;
}

/** A message, as a toast that stays or in the Notifications panel. */
export interface NotifyStep {
  do: "notify";
  kind: (typeof KINDS)[number];
  title: string;
  detail: string | null;
  source: string | null;
  /** How long ago it came. */
  minutesAgo: number;
}

/** A question that stays open in the picture. */
export interface ConfirmStep {
  do: "confirm";
  title: string;
  message: string;
  confirmLabel: string;
  danger: boolean;
}

export interface PromptStep {
  do: "prompt";
  title: string;
  label: string;
  initial: string;
  confirmLabel: string;
  /** The label of the second field and of the box, which is checked. */
  secondLabel: string;
  checkbox: string;
}

export interface Scene {
  name: string;
  demo: (typeof DEMOS)[number];
  /** The folder that is opened, by its path in the demo; empty for the demo itself, null for the welcome screen. */
  folder: string | null;
  /** The window's content in points. */
  width: number;
  height: number;
  steps: SceneStep[];
  /** What settings.json holds, in both apps. */
  settings: Record<string, unknown>;
  /** What state.json holds, in both apps: the bars and the Changes panel show, the right side is closed. */
  state: Record<string, unknown>;
  /** A text that must be on the screen. */
  waitFor: string;
  /** What the current app shows here and the native one does not yet, for the report. */
  missing: string[];
}

type Json = Record<string, unknown>;

/** Reads the fields of one JSON object, and names the scene when one is wrong. */
class Fields {
  constructor(
    private readonly place: string,
    private readonly data: Json,
    known: string[],
  ) {
    const extra = Object.keys(data).filter((key) => !known.includes(key));
    if (extra.length > 0) {
      this.fail(`does not know ${extra.join(", ")}`);
    }
  }

  fail(problem: string): never {
    throw new Error(`${this.place} ${problem}`);
  }

  text(key: string): string {
    const value = this.data[key];
    return typeof value === "string" ? value : this.fail(`needs a text "${key}"`);
  }

  size(key: string): number {
    const value = this.data[key];
    return typeof value === "number" && Number.isInteger(value) && value > 0
      ? value
      : this.fail(`needs a whole number "${key}"`);
  }

  optionalText(key: string): string | null {
    return this.data[key] === undefined ? null : this.text(key);
  }

  flag(key: string): boolean {
    const value = this.data[key];
    return typeof value === "boolean" ? value : this.fail(`needs true or false for "${key}"`);
  }

  list(key: string): unknown[] {
    const value = this.data[key];
    return Array.isArray(value) ? value : this.fail(`needs a list "${key}"`);
  }

  texts(key: string): string[] {
    return this.list(key).map((text) => (typeof text === "string" ? text : this.fail(`needs only texts in "${key}"`)));
  }

  oneOf<Word extends string>(key: string, words: readonly Word[]): Word {
    const value = this.text(key);
    return words.find((word) => word === value) ?? this.fail(`has no "${key}" called "${value}"`);
  }
}

function object(value: unknown): Json {
  return value !== null && typeof value === "object" && !Array.isArray(value) ? (value as Json) : {};
}

function parseStep(place: string, value: unknown): SceneStep {
  const data = object(value);
  const fields = (...keys: string[]) => new Fields(place, data, ["do", ...keys]);
  switch (data.do) {
    case "openFolder":
      return { do: "openFolder", folder: fields("folder").text("folder") };
    case "openFolders": {
      const step = fields("folders");
      const folders = step.list("folders");
      return {
        do: "openFolders",
        folders: folders.map((folder) => (typeof folder === "string" ? folder : step.fail("has no text folder"))),
      };
    }
    case "activate":
      return { do: "activate", repository: fields("repository").text("repository") };
    case "openMenu":
      return { do: "openMenu", menu: fields("menu").oneOf("menu", MENUS) };
    case "openShortcuts":
      fields();
      return { do: "openShortcuts" };
    case "selectFile": {
      const step = fields("repository", "path", "area");
      return {
        do: "selectFile",
        repository: step.text("repository"),
        path: step.text("path"),
        area: step.oneOf("area", AREAS),
      };
    }
    case "fold": {
      const step = fields("repository", "group");
      const group = data.group === undefined ? null : step.oneOf("group", GROUPS);
      return { do: "fold", repository: group === "clean" ? null : step.text("repository"), group };
    }
    case "resize": {
      const step = fields("width", "height");
      return { do: "resize", width: step.size("width"), height: step.size("height") };
    }
    case "notify": {
      const step = fields("kind", "title", "detail", "source", "minutesAgo");
      return {
        do: "notify",
        kind: step.oneOf("kind", KINDS),
        title: step.text("title"),
        detail: step.optionalText("detail"),
        source: step.optionalText("source"),
        minutesAgo: data.minutesAgo === undefined ? 0 : step.size("minutesAgo"),
      };
    }
    case "confirm": {
      const step = fields("title", "message", "confirmLabel", "danger");
      return {
        do: "confirm",
        title: step.text("title"),
        message: step.text("message"),
        confirmLabel: step.text("confirmLabel"),
        danger: step.flag("danger"),
      };
    }
    case "prompt": {
      const step = fields("title", "label", "initial", "confirmLabel", "secondLabel", "checkbox");
      return {
        do: "prompt",
        title: step.text("title"),
        label: step.text("label"),
        initial: step.text("initial"),
        confirmLabel: step.text("confirmLabel"),
        secondLabel: step.text("secondLabel"),
        checkbox: step.text("checkbox"),
      };
    }
    case "pickRepository":
      fields();
      return { do: "pickRepository" };
    case "openWelcomePage":
      return { do: "openWelcomePage", page: fields("page").oneOf("page", WELCOME_PAGES) };
    case "searchProjects":
      return { do: "searchProjects", text: fields("text").text("text") };
    case "clickFile":
      return { do: "clickFile", path: fields("path").text("path") };
    case "addFile":
      return { do: "addFile", path: fields("path").text("path") };
    case "openFileMenu": {
      const step = fields("path", "x", "y");
      return { do: "openFileMenu", path: step.text("path"), x: step.size("x"), y: step.size("y") };
    }
    case "chooseItem":
      return { do: "chooseItem", label: fields("label").text("label") };
    case "openFiles": {
      const step = fields("files", "pinned", "preview");
      return {
        do: "openFiles",
        files: step.texts("files"),
        pinned: data.pinned === undefined ? [] : step.texts("pinned"),
        preview: step.optionalText("preview"),
      };
    }
    case "typeText":
      return { do: "typeText", text: fields("text").text("text") };
    default:
      throw new Error(`${place} has no step called "${String(data.do)}"`);
  }
}

export function parseScene(name: string, value: unknown): Scene {
  const place = `Scene ${name}`;
  const keys = ["demo", "folder", "width", "height", "steps", "settings", "layout", "waitFor", "missing"];
  const data = object(value);
  const fields = new Fields(place, data, keys);
  const missing = fields.list("missing");
  const waitFor = fields.text("waitFor");
  if (waitFor === "") {
    fields.fail("waits for nothing");
  }
  return {
    name,
    demo: fields.oneOf("demo", DEMOS),
    folder: fields.optionalText("folder"),
    width: fields.size("width"),
    height: fields.size("height"),
    steps: fields.list("steps").map((step, index) => parseStep(`${place}, step ${index + 1},`, step)),
    settings: object(data.settings),
    state: { explorerOpen: false, ...object(data.layout) },
    waitFor,
    missing: missing.map((words) => (typeof words === "string" ? words : fields.fail("has a missing that is no text"))),
  };
}

export function readScenes(folder: string): Scene[] {
  const names = readdirSync(folder)
    .filter((file) => file.endsWith(".json"))
    .map((file) => file.slice(0, -".json".length))
    .sort();
  if (names.length === 0) {
    throw new Error(`No scenes in ${folder}`);
  }
  return names.map((name) => parseScene(name, JSON.parse(readFileSync(join(folder, `${name}.json`), "utf8"))));
}
