// A scene's steps in the current app's page. They click what a person clicks and leave no trace of the pointer or the
// keyboard: the native app's steps have none either.
import { realpathSync } from "node:fs";
import { basename, join } from "node:path";
import type { Locator, Page } from "playwright";
import { tabUrl } from "../../../src/lib/browser/tabs";
import { rowElementId } from "../../../src/lib/views/changes/fileStatus";
import type { FoldGroup, HeaderMenu, Scene, SceneStep, WelcomePage } from "./scenes";
import {
  askOnPage,
  editTextOnPage,
  findOnPage,
  newFileOnPage,
  notifyOnPage,
  openFilesOnPage,
  openPopupOnPage,
  splitOnPage,
} from "./webMessages";

const GROUP_TITLES: Record<FoldGroup, string> = {
  clean: "No Changes",
  conflicts: "Conflicts",
  staged: "Staged",
  unstaged: "Changes",
};

const PAGE_TITLES: Record<WelcomePage, string> = {
  projects: "Projects",
  customize: "Customize",
  learn: "Learn",
};

/** What the native app says when it is not started from its bundle, as for the pictures. */
const NATIVE_VERSION = "0.0.0";

export function sceneFolder(demoFolder: string, folder: string): string {
  return folder === "" ? demoFolder : join(demoFolder, folder);
}

export class WebSteps {
  constructor(
    private readonly page: Page,
    private readonly demoFolder: string,
    /** The absolute path of the open folder. */
    private openFolder: string,
  ) {}

  async run(scene: Scene): Promise<void> {
    for (const step of scene.steps) {
      await this.waitUntilRead();
      await this.step(step);
    }
    await this.leaveNoTrace();
  }

  /** What is still loading, or null. */
  async unfinished(): Promise<string | null> {
    const loading = this.page.getByText(/^(Opening |Reading changes|reading status$|Looking for repositories)/);
    // All at once: a text that is counted first may be gone when it is read.
    return (await loading.allInnerTexts())[0] ?? null;
  }

  /** A step needs every row, so it waits for the statuses. */
  private async waitUntilRead(): Promise<void> {
    const end = Date.now() + 20_000;
    for (let reason = await this.unfinished(); reason !== null; reason = await this.unfinished()) {
      if (Date.now() > end) {
        throw new Error(`no step after 20 seconds: ${reason}`);
      }
      await this.page.waitForTimeout(100);
    }
  }

  private async step(step: SceneStep): Promise<void> {
    switch (step.do) {
      case "openFolder":
        await this.open([step.folder]);
        break;
      case "openFolders":
        await this.open(step.folders);
        break;
      case "activate":
        await this.openMenu("repository");
        await this.page
          .getByRole("menuitem")
          .filter({ has: this.page.getByText(basename(step.repository), { exact: true }) })
          .first()
          .click();
        break;
      case "openMenu":
        await this.openMenu(step.menu);
        break;
      case "openShortcuts":
        await this.openShortcuts();
        break;
      case "selectFile":
        await this.changeRow(step).click();
        break;
      case "openChangeMenu":
        await this.rightClick(this.changeRow(step), step);
        break;
      case "fold":
        await this.fold(step.repository, step.group);
        break;
      case "resize":
        await this.page.setViewportSize({ width: step.width, height: step.height });
        break;
      case "notify":
        await notifyOnPage(this.page, step);
        break;
      case "confirm":
      case "prompt":
        await askOnPage(this.page, step);
        await this.page.getByRole("dialog", { name: step.title }).waitFor();
        break;
      case "pickRepository":
        await this.page.getByTitle(/^Repository .* Click to select a repository\.$/).click();
        await this.page.getByRole("dialog", { name: "Select a Repository" }).waitFor();
        break;
      case "openWelcomePage":
        await this.page.getByRole("navigation", { name: "Welcome sections" }).getByText(PAGE_TITLES[step.page]).click();
        await this.page.getByRole("tabpanel", { name: PAGE_TITLES[step.page] }).waitFor();
        break;
      case "searchProjects":
        await this.page.getByLabel("Search projects").fill(step.text);
        break;
      case "clickFile": {
        const row = this.fileRow(step.path);
        const wasOpen = await row.getAttribute("aria-expanded");
        // To the row itself, not to a point: a deleted file that shows up meanwhile moves the rows.
        await row.dispatchEvent("click", { detail: 1 });
        if (wasOpen !== null) {
          await row.and(this.page.locator(`[aria-expanded="${wasOpen !== "true"}"]`)).waitFor();
        }
        break;
      }
      case "addFile":
        // Cmd on macOS, Ctrl elsewhere: the page only looks at its own.
        await this.fileRow(step.path).dispatchEvent("click", { detail: 1, metaKey: true, ctrlKey: true });
        break;
      case "openFileMenu":
        await this.rightClick(this.fileRow(step.path), step);
        break;
      case "chooseItem":
        await this.page
          .getByRole("menu")
          .getByRole("menuitem")
          .filter({ has: this.page.getByText(step.label, { exact: true }) })
          .first()
          .click();
        break;
      case "openFiles":
        await openFilesOnPage(this.page, this.demoFolder, step);
        break;
      case "split":
        await splitOnPage(this.page, step.direction);
        break;
      case "newFile":
        await newFileOnPage(this.page);
        break;
      case "editText":
        await editTextOnPage(this.page, step.text);
        break;
      case "showCode":
        await this.showCode(step.folds, step.rows);
        break;
      case "find":
        await findOnPage(this.page, step);
        break;
      case "openPopup":
        await openPopupOnPage(this.page, step.popup, step.text);
        break;
      case "typeText":
        await this.page.getByRole("dialog").getByRole("textbox").first().fill(step.text);
        break;
    }
  }

  private async showCode(folds: number[], rows: number): Promise<void> {
    for (const line of folds) {
      const number = this.page.locator(".cm-lineNumbers .cm-gutterElement").getByText(String(line), { exact: true });
      const row = await number.last().boundingBox();
      const arrows = await this.page.locator(".cm-foldGutter").first().boundingBox();
      if (!row || !arrows) {
        throw new Error(`Line ${line} has no arrow in view`);
      }
      await this.page.mouse.click(arrows.x + arrows.width / 2, row.y + row.height / 2);
    }
    await this.page.mouse.move(0, 0);
    await this.page
      .locator(".cm-scroller")
      .first()
      .evaluate((scroller, count) => {
        const row = scroller.querySelector(".cm-line")?.getBoundingClientRect().height ?? 0;
        const padding = parseFloat(getComputedStyle(scroller.querySelector(".cm-content") ?? scroller).paddingTop);
        // Half a row more: at the edge of one a fraction would say which row is the first.
        scroller.scrollTop = count === 0 ? 0 : padding + (count + 0.5) * row;
      }, rows);
  }

  private changeRow(step: Extract<SceneStep, { do: "selectFile" | "openChangeMenu" }>): Locator {
    return this.page.locator(`[id="${rowElementId({ ...step, repoRoot: join(this.openFolder, step.repository) })}"]`);
  }

  /** Opens a row's menu at a point. Made in the page: Playwright's own event of this name has no point. */
  private async rightClick(row: Locator, point: { x: number; y: number }): Promise<void> {
    await row.evaluate(
      (element, at) =>
        element.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true, button: 2, ...at })),
      { clientX: point.x, clientY: point.y },
    );
    await this.page.getByRole("menu").first().waitFor();
  }

  /** A row of the Files panel, by its path in the demo. */
  private fileRow(path: string): Locator {
    return this.page.locator(`[data-tree-id="${join(this.demoFolder, path)}"]`);
  }

  /** The welcome screen, before anything opened: a folder that opens first would be a recent one. */
  async openWelcome(address: string): Promise<void> {
    // Only for the cookie that lets the page in.
    await this.page.request.get(address);
    await this.page.goto(tabUrl(address, { folderPaths: [], workspaceFile: null }));
    const version = this.page.getByText(/^\d+\.\d+\.\d+\S*$/).first();
    await version.waitFor();
    await version.evaluate((line, text) => {
      line.textContent = text;
    }, NATIVE_VERSION);
  }

  private async open(folders: string[]): Promise<void> {
    const folderPaths = folders.map((folder) => realpathSync(sceneFolder(this.demoFolder, folder)));
    this.openFolder = folderPaths[0];
    await this.page.goto(tabUrl(this.page.url(), { folderPaths, workspaceFile: null }));
    const name = folderPaths.map((folderPath) => basename(folderPath)).join(", ");
    await this.page.getByRole("banner").getByText(name, { exact: true }).first().waitFor();
  }

  /** The app opens it where the pointer is: at the button's lower left corner, where the native app's menu is. */
  private async openMenu(menu: HeaderMenu): Promise<void> {
    const button =
      menu === "repository"
        ? this.page.getByTitle(/^Active repository: /)
        : this.page.getByRole("banner").locator("button[aria-haspopup=menu][title]").first();
    const box = await button.boundingBox();
    if (box === null) {
      throw new Error(`no ${menu} menu in the header`);
    }
    await button.dispatchEvent("click", { clientX: box.x, clientY: box.y + box.height + 2, detail: 1 });
    await this.page.getByRole("menu").first().waitFor();
  }

  /**
   * By the page's menu bar, whose row the pictures hide with the menu it opens: something hidden is not found by its
   * role, and takes only a click that is sent to it.
   */
  private async openShortcuts(): Promise<void> {
    const item = (place: string, words: RegExp) =>
      this.page.locator(`[role="${place}"] [role="menuitem"]`).filter({ hasText: words });
    await item("menubar", /^\s*Help\s*$/).dispatchEvent("click", { detail: 1 });
    await item("menu", /^\s*Keyboard Shortcuts/).dispatchEvent("click", { detail: 1 });
    await this.page.getByRole("dialog", { name: "Keyboard Shortcuts" }).waitFor();
  }

  private async fold(repository: string | null, group: FoldGroup | null): Promise<void> {
    const list = this.page.getByRole("listbox", { name: "Changed files" });
    let place: Locator = list;
    if (repository !== null) {
      const name = basename(repository === "" ? this.openFolder : repository);
      place = list.getByRole("group", { name, exact: true });
      if (group === null) {
        // The heading is the first with a tooltip. On its arrow: its buttons keep their clicks, and its name may have
        // no room at all.
        await place
          .locator("[title]")
          .first()
          .click({ position: { x: 12, y: 12 } });
        return;
      }
    }
    if (group !== null) {
      // "Staged" and its count.
      await place.getByRole("button", { name: new RegExp(`^${GROUP_TITLES[group]}\\s*\\d+$`) }).click();
    }
  }

  private async leaveNoTrace(): Promise<void> {
    await this.page.mouse.move(-1, -1);
    await this.page.evaluate(() => {
      if (document.activeElement instanceof HTMLElement) {
        document.activeElement.blur();
      }
      // A click scrolls to its row.
      for (const list of document.querySelectorAll("[role='listbox']")) {
        list.scrollTop = 0;
      }
    });
  }
}
