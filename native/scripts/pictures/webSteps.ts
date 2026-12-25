// A scene's steps in the current app's page. They click what a person clicks and leave no trace of the pointer or the
// keyboard: the native app's steps have none either.
import { realpathSync } from "node:fs";
import { basename, join } from "node:path";
import type { Locator, Page } from "playwright";
import { tabUrl } from "../../../src/lib/browser/tabs";
import { rowElementId } from "../../../src/lib/views/changes/fileStatus";
import type { FoldGroup, Scene, SceneStep } from "./scenes";

const GROUP_TITLES: Record<FoldGroup, string> = {
  clean: "No Changes",
  conflicts: "Conflicts",
  staged: "Staged",
  unstaged: "Changes",
};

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
        this.openFolder = realpathSync(sceneFolder(this.demoFolder, step.folder));
        await this.page.goto(tabUrl(this.page.url(), { folderPaths: [this.openFolder], workspaceFile: null }));
        await this.page.getByRole("banner").getByText(basename(this.openFolder), { exact: true }).first().waitFor();
        break;
      case "selectFile": {
        const repoRoot = step.repository === "" ? this.openFolder : join(this.openFolder, step.repository);
        const rowId = rowElementId({ repoRoot, path: step.path, area: step.area });
        await this.page.locator(`[id="${rowId}"]`).click();
        break;
      }
      case "fold":
        await this.fold(step.repository, step.group);
        break;
      case "resize":
        await this.page.setViewportSize({ width: step.width, height: step.height });
        break;
    }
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
