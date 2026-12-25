// Picture work done in the WebKit page the parity tools already have open: drawing web | Swift | diff for a look at
// what differs (the pixels for compare.ts come from png.ts, without the page).
import type { Page } from "playwright";
import { CHANNEL_TOLERANCE } from "./compare";

/** The window every scenario is drawn in; a component's `vw` and `vh` are shares of it. */
export const PAGE_SIZE = { width: 1000, height: 800 } as const;

/** WebKit leaves out a block with `content-visibility: auto` that it takes for off screen, such as the first one of a
 *  Markdown editor that lost the focus. The picture shows them all, each still a box of its own as with `auto`. */
async function drawEveryBlock(): Promise<void> {
  for (const block of document.querySelectorAll<HTMLElement>("#frame *")) {
    if (getComputedStyle(block).getPropertyValue("content-visibility") === "auto") {
      block.style.setProperty("content-visibility", "visible");
      block.style.setProperty("contain", "layout style paint");
    }
  }
  await new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done)));
}

/**
 * The scenario's frame as WebKit draws it, animations at rest: endless ones at their start, others at their end. The
 * app's page hides what its window has no room for, so a larger frame gets a larger window for its picture, and a few
 * frames to draw what came into view (an editor draws only the lines in sight).
 */
export async function framePicture(page: Page, path?: string): Promise<Buffer> {
  await page.evaluate(drawEveryBlock);
  const frame = page.locator("#frame");
  const box = await frame.boundingBox();
  const width = Math.max(PAGE_SIZE.width, Math.ceil(box?.width ?? 0));
  const height = Math.max(PAGE_SIZE.height, Math.ceil(box?.height ?? 0));
  const isLarger = width > PAGE_SIZE.width || height > PAGE_SIZE.height;
  if (isLarger) {
    await page.setViewportSize({ width, height });
    await page.evaluate(async () => {
      for (let turn = 0; turn < 10; turn += 1) {
        await new Promise((done) => requestAnimationFrame(done));
      }
    });
  }
  const picture = await frame.screenshot({ path, animations: "disabled" });
  if (isLarger) {
    await page.setViewportSize(PAGE_SIZE);
  }
  return picture;
}

/** web | Swift | the pixels that differ beyond the tolerance in magenta, as a base64 PNG. */
export async function sideBySidePng(page: Page, webPng: string, swiftPng: string): Promise<string> {
  return page.evaluate(
    async ([webData, swiftData, tolerance]) => {
      const load = async (data: string) => {
        const image = new Image();
        image.src = `data:image/png;base64,${data}`;
        await image.decode();
        return image;
      };
      const [a, b] = [await load(webData as string), await load(swiftData as string)];
      const width = Math.max(a.width, b.width);
      const height = Math.max(a.height, b.height);
      const canvas = document.createElement("canvas");
      canvas.width = width * 3;
      canvas.height = height;
      const context = canvas.getContext("2d") as CanvasRenderingContext2D;
      context.drawImage(a, 0, 0);
      context.drawImage(b, width, 0);
      const pa = context.getImageData(0, 0, width, height).data;
      const pb = context.getImageData(width, 0, width, height).data;
      context.drawImage(b, width * 2, 0);
      const out = context.getImageData(width * 2, 0, width, height);
      for (let index = 0; index < pa.length; index += 4) {
        const worst = Math.max(...[0, 1, 2, 3].map((channel) => Math.abs(pa[index + channel] - pb[index + channel])));
        if (worst > (tolerance as number)) {
          out.data.set([255, 0, 255, 255], index);
        }
      }
      context.putImageData(out, width * 2, 0);
      return canvas.toDataURL("image/png").split(",")[1];
    },
    [webPng, swiftPng, CHANNEL_TOLERANCE] as const,
  );
}
