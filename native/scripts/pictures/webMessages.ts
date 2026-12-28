// Messages, questions and tabs in the current app's page. They come from its own stores, which are found among the
// modules the page has loaded: a push that fails or a question before a delete would need a real one, a file in the
// Files panel must be near the rows in view, and `src/` has no door for it.
import { basename, join } from "node:path";
import type { Page } from "playwright";
import type { ConfirmStep, NotifyStep, OpenFilesStep, PromptStep, ScenePopup, SplitDirection } from "./scenes";

/** As `SceneNote.margin` in the native app: a picture taken a moment later still says the same minutes. */
const MARGIN_MS = 35_000;

/** `toast` of src/lib/ui/toast.svelte.ts, as far as it is used here. */
interface ToastStore {
  items: { id: number }[];
  show(kind: string, title: string, detail?: string, options?: { source: string | null }): void;
  hold(toastId: number, held: boolean): void;
}

/** `dialogs` of src/lib/ui/dialog.svelte.ts. */
interface DialogStore {
  confirm(options: object): Promise<boolean>;
  prompt(options: object): Promise<object | null>;
}

/** `repoStore` of src/lib/stores/repo.svelte.ts. */
interface RepoStore {
  openFile(filePath: string, options?: { pin: boolean }): Promise<void>;
  setTabPinned(tabPath: string, pinned: boolean): void;
  newUntitledTab(): string | null;
  split(shownTab: string | null, direction: SplitDirection): void;
  /** The tab that shows. */
  readonly openFilePath: string | null;
}

/** `fileCommands` of src/lib/stores/fileCommands.svelte.ts. */
interface TextStore {
  /** False while the tab has no editor yet. */
  replaceText(tabPath: string, text: string): boolean;
}

interface PageStores {
  toast: ToastStore;
  dialogs: DialogStore;
  repos: RepoStore;
  texts: TextStore;
}

type StoresWindow = Window & { nibtreePictures?: PageStores };

/** Finds the page's stores by what they can do, as a build renames what its modules export. */
async function findStores(page: Page): Promise<void> {
  const found = await page.evaluate(async () => {
    const holder = window as StoresWindow;
    if (holder.nibtreePictures) {
      return true;
    }
    const scripts = performance.getEntriesByType("resource").map((entry) => entry.name);
    const exported: unknown[] = [];
    for (const url of new Set(scripts.filter((name) => /\.js(\?|$)/.test(name)))) {
      exported.push(...Object.values((await import(url)) as object));
    }
    const having = <Store>(...methods: string[]) =>
      exported.find(
        (value) =>
          typeof value === "object" &&
          value !== null &&
          methods.every((method) => typeof (value as Record<string, unknown>)[method] === "function"),
      ) as Store | undefined;
    const toast = having<ToastStore>("show", "hold", "runNotificationAction");
    const dialogs = having<DialogStore>("confirm", "prompt", "choose", "pick");
    const repos = having<RepoStore>("openFile", "setTabPinned", "openPseudoTab");
    const texts = having<TextStore>("replaceText", "setViewMode", "register");
    if (!toast || !dialogs || !repos || !texts) {
      return false;
    }
    holder.nibtreePictures = { toast, dialogs, repos, texts };
    return true;
  });
  if (!found) {
    throw new Error("the page's stores are not among its modules");
  }
}

/** Tells a message, as old as the step says. A toast stays, as under the pointer. */
export async function notifyOnPage(page: Page, step: NotifyStep): Promise<void> {
  await findStores(page);
  const age = step.minutesAgo > 0 ? step.minutesAgo * 60_000 + MARGIN_MS : 0;
  await page.evaluate(
    ({ kind, title, detail, source, ageMs }) => {
      const stores = (window as StoresWindow).nibtreePictures;
      const now = Date.now;
      Date.now = () => now() - ageMs;
      try {
        stores?.toast.show(kind, title, detail ?? undefined, { source });
      } finally {
        Date.now = now;
      }
      for (const item of stores?.toast.items ?? []) {
        stores?.toast.hold(item.id, true);
      }
    },
    { ...step, ageMs: age },
  );
}

/** Asks a question and does not wait for its answer. */
export async function askOnPage(page: Page, step: ConfirmStep | PromptStep): Promise<void> {
  await findStores(page);
  await page.evaluate((asked) => {
    const dialogs = (window as StoresWindow).nibtreePictures?.dialogs;
    if (asked.do === "confirm") {
      const { title, message, confirmLabel, danger } = asked;
      void dialogs?.confirm({ title, message, confirmLabel, danger });
    } else {
      const { title, label, initial, confirmLabel } = asked;
      void dialogs?.prompt({
        title,
        label,
        initial,
        confirmLabel,
        checkbox: { label: asked.checkbox, checked: true },
        secondary: { label: asked.secondLabel },
      });
    }
  }, step);
}

/** Opens tabs as clicks in the Files panel do: a double click opens one that stays, a single one the preview tab. */
export async function openFilesOnPage(page: Page, demoFolder: string, step: OpenFilesStep): Promise<void> {
  await findStores(page);
  const inDemo = (path: string) => join(demoFolder, path);
  await page.evaluate(
    async ({ files, pinned, preview }) => {
      const repos = (window as StoresWindow).nibtreePictures?.repos;
      for (const filePath of files) {
        await repos?.openFile(filePath, { pin: true });
      }
      for (const filePath of pinned) {
        repos?.setTabPinned(filePath, true);
      }
      if (preview !== null) {
        await repos?.openFile(preview);
      }
    },
    {
      files: step.files.map(inDemo),
      pinned: step.pinned.map(inDemo),
      preview: step.preview === null ? null : inDemo(step.preview),
    },
  );
  const last = step.preview ?? step.files.at(-1);
  if (last) {
    await page
      .locator('[role="tab"][aria-selected="true"]')
      .filter({ hasText: basename(last) })
      .waitFor();
  }
}

/** Window > Split Right or Split Down. */
export async function splitOnPage(page: Page, direction: SplitDirection): Promise<void> {
  await findStores(page);
  const groups = page.locator('section[aria-label^="Editor group "]');
  // A lone group has another name.
  const before = Math.max(1, await groups.count());
  await page.evaluate((side) => {
    const repos = (window as StoresWindow).nibtreePictures?.repos;
    repos?.split(repos.openFilePath, side);
  }, direction);
  await groups.nth(before).waitFor();
}

/** File > New File. */
export async function newFileOnPage(page: Page): Promise<void> {
  await findStores(page);
  await page.evaluate(() => void (window as StoresWindow).nibtreePictures?.repos.newUntitledTab());
}

/** Puts another text into the editor that shows, once it is there. */
export async function editTextOnPage(page: Page, text: string): Promise<void> {
  await findStores(page);
  await page.waitForFunction((typed) => {
    const stores = (window as StoresWindow).nibtreePictures;
    const tabPath = stores?.repos.openFilePath ?? null;
    return tabPath !== null && (stores?.texts.replaceText(tabPath, typed) ?? false);
  }, text);
}

/** Opens the find bar of the editor that shows, with its Replace row for a replacement, and looks for a text. */
export async function findOnPage(
  page: Page,
  step: { text: string; regex: boolean; replacement: string | null },
): Promise<void> {
  await page.locator(".cm-content").first().focus();
  await page.keyboard.press(step.replacement === null ? "ControlOrMeta+f" : "ControlOrMeta+r");
  const bar = page.locator(".cm-find-bar").first();
  if (step.regex) {
    await bar.getByRole("button", { name: /^Regex/ }).click();
  }
  await bar.getByRole("textbox", { name: "Find", exact: true }).fill(step.text);
  if (step.replacement !== null) {
    await bar.getByRole("textbox", { name: "Replace", exact: true }).fill(step.replacement);
  }
  // Neither a ring nor a caret, as in the native app's picture.
  await page.evaluate(() => (document.activeElement as HTMLElement | null)?.blur());
}

const POPUP_ITEMS: Record<ScenePopup, RegExp> = {
  quickOpen: /^\s*Go to File/,
  fileSearch: /^\s*Search Everywhere/,
  recentFiles: /^\s*Recent Files/,
  goToSymbol: /^\s*Go to Symbol/,
  findInFiles: /^\s*Find in Files/,
  replaceInFiles: /^\s*Replace in Files/,
  navigationBar: /^\s*Jump to Navigation Bar/,
};

/**
 * By the page's menu bar, which the pictures hide: a browser may keep the keys for itself. Then the field loses the
 * keyboard: the native app's picture has no caret either.
 */
export async function openPopupOnPage(page: Page, popup: ScenePopup, text: string): Promise<void> {
  const item = (place: string, words: RegExp) =>
    page.locator(`[role="${place}"] [role="menuitem"]`).filter({ hasText: words }).first();
  await item("menubar", /^\s*Edit\s*$/).dispatchEvent("click", { detail: 1 });
  await item("menu", POPUP_ITEMS[popup]).dispatchEvent("click", { detail: 1 });
  const field = page
    .getByRole("dialog")
    .getByRole(popup === "navigationBar" ? "combobox" : "textbox")
    .first();
  await field.waitFor();
  // Once the index is done nothing asks a second time: of two questions at once the core may answer the last with none.
  await page.waitForTimeout(300);
  await page
    .getByText(/^Indexing/)
    .first()
    .waitFor({ state: "hidden" });
  await field.fill(text);
  await page.evaluate(() => (document.activeElement as HTMLElement | null)?.blur());
}
