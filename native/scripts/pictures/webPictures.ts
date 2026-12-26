// The current app's pictures: its browser version (nibtree-browser) in WebKit, on the same demos, at the same size and
// scale, with a home folder of its own for each picture.
import { mkdirSync, mkdtempSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { type Browser, type Page, webkit } from "playwright";
import { type Options, startBrowserServer } from "../../../scripts/ui-test/server";
import { pictureName } from "./pairs";
import { type Scene, type Theme, THEMES } from "./scenes";
import { pictureAtRest } from "./settle";
import { sceneFolder, WebSteps } from "./webSteps";

/** Nothing is fetched or asked meanwhile. */
function preferences(theme: Theme) {
  return {
    theme,
    autoFetch: false,
    checkForUpdates: false,
    localHistoryEnabled: false,
  };
}

/**
 * The header as the desktop app has it: the browser version adds a row of menus, which is the system's menu bar on
 * macOS, and leaves no room for the window buttons (AppHeader.svelte's `controls`).
 */
const DESKTOP_HEADER = `
  .header.with-menu {
    height: var(--app-header-height) !important;
    grid-template-rows: none !important;
    padding-left: var(--app-header-controls-inset) !important;
  }
  .header.with-menu .menu-row { display: none !important; }
  /* The welcome screen has no header: its menus stand where the desktop app has a strip for the window's buttons. */
  .menu-bar:not(.bare) {
    height: var(--app-header-height) !important;
    border: none !important;
    visibility: hidden;
  }
`;

/** Added to every page the tab loads, as a step may load another. */
function addStyle(css: string): void {
  document.addEventListener("DOMContentLoaded", () => {
    const style = document.createElement("style");
    style.textContent = css;
    document.head.append(style);
  });
}

function makeHome(scene: Scene, theme: Theme): string {
  const home = realpathSync(mkdtempSync(join(tmpdir(), "nibtree-pictures-")));
  const settings = join(home, ".nibtree-browser");
  mkdirSync(settings);
  writeFileSync(join(settings, "settings.json"), JSON.stringify({ ...preferences(theme), ...scene.settings }));
  writeFileSync(join(settings, "state.json"), JSON.stringify(scene.state));
  return home;
}

async function openPage(browser: Browser, scene: Scene, theme: Theme): Promise<Page> {
  const context = await browser.newContext({
    viewport: { width: scene.width, height: scene.height },
    deviceScaleFactor: 2,
    colorScheme: theme,
    timezoneId: "UTC",
    locale: "en-US",
  });
  await context.addInitScript(addStyle, DESKTOP_HEADER);
  return context.newPage();
}

async function drawScene(
  browser: Browser,
  options: Options,
  demoFolder: string,
  scene: Scene,
  theme: Theme,
): Promise<Uint8Array> {
  const home = makeHome(scene, theme);
  const folder = realpathSync(sceneFolder(demoFolder, scene.folder ?? ""));
  const env = {
    ...process.env,
    HOME: home,
    USERPROFILE: home,
    GIT_CONFIG_NOSYSTEM: "1",
    TZ: "UTC",
    LANG: "en_US.UTF-8",
  };
  const server = startBrowserServer(options, folder, env);
  let page: Page | null = null;
  try {
    page = await openPage(browser, scene, theme);
    const errors: string[] = [];
    page.on("pageerror", (error) => errors.push(error.message));
    const steps = new WebSteps(page, demoFolder, folder);
    if (scene.folder === null) {
      await steps.openWelcome(await server.url);
    } else {
      await page.goto(await server.url);
      await page.getByRole("banner").waitFor();
    }
    await steps.run(scene);
    await page.getByText(scene.waitFor).first().waitFor({ state: "attached", timeout: 20_000 });
    const shown = page;
    const picture = await pictureAtRest({
      unfinished: () => steps.unfinished(),
      picture: () => shown.screenshot({ animations: "disabled", caret: "hide" }),
      limitMs: 20_000,
      pauseMs: 300,
    });
    if (errors.length > 0) {
      throw new Error(`the page failed: ${errors.join("; ")}`);
    }
    return picture;
  } finally {
    await page?.context().close();
    server.process.kill();
    rmSync(home, { recursive: true, force: true });
  }
}

/** Draws every scene into `outFolder`; returns what went wrong, so one bad scene does not hide the others. */
export async function drawWebPictures(
  scenes: Scene[],
  options: Options,
  demosFolder: string,
  outFolder: string,
): Promise<string[]> {
  mkdirSync(outFolder, { recursive: true });
  const problems: string[] = [];
  const browser = await webkit.launch();
  for (const scene of scenes) {
    const demoFolder = realpathSync(join(demosFolder, `${scene.demo} demo`));
    for (const theme of THEMES) {
      const fileName = pictureName(scene, theme);
      try {
        writeFileSync(join(outFolder, fileName), await drawScene(browser, options, demoFolder, scene, theme));
        console.log(`Drew ${fileName}`);
      } catch (error) {
        problems.push(`${fileName}: ${error instanceof Error ? error.message : String(error)}`);
      }
    }
  }
  await browser.close();
  return problems;
}
