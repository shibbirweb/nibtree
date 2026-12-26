// The page with both pictures of every scene, and the same numbers as a table for the job's summary.
import type { Match } from "../../../ui/swift/scripts/parity/compare";
import type { PicturePair } from "./pairs";

export interface PictureResult extends PicturePair {
  match: Match;
}

/** Under this share a scene needs a line in the part's results that says what differs and why. */
const EXPLAIN_BELOW = 0.99;

export function percent(match: Match): string {
  // Cut, not rounded: 98.999 is not 99.
  return match.sameSize ? `${(Math.floor(match.ratio * 10_000) / 100).toFixed(2)}%` : "another size";
}

function escapeHtml(text: string): string {
  return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

function needsWords(result: PictureResult): boolean {
  return !result.match.sameSize || result.match.ratio < EXPLAIN_BELOW;
}

export function summaryTable(results: PictureResult[]): string {
  const rows = results.map((result) => {
    const note = needsWords(result) ? "to explain" : "";
    return `| ${result.scene.name} | ${result.theme} | ${percent(result.match)} | ${note} |`;
  });
  return ["| Scene | Theme | Match | |", "|---|---|---|---|", ...rows, ""].join("\n");
}

function section(result: PictureResult): string {
  const { scene, theme, fileName, match } = result;
  const file = encodeURIComponent(fileName);
  const steps = scene.steps.map((step) => `<li><code>${escapeHtml(JSON.stringify(step))}</code></li>`).join("");
  const missing = scene.missing.map((words) => `<li>${escapeHtml(words)}</li>`).join("");
  const opened = scene.folder === null ? "no folder" : `folder "${scene.folder}"`;
  return `<section>
<h2>${escapeHtml(scene.name)}, ${theme}: ${percent(match)}</h2>
<p>${escapeHtml(scene.demo)} demo, ${escapeHtml(opened)}, ${scene.width} x ${scene.height}</p>
${steps ? `<ol>${steps}</ol>` : ""}
<p><a href="web/${file}">Current app</a> | <a href="native/${file}">Native app</a> | difference in magenta</p>
<a href="both/${file}"><img src="both/${file}" loading="lazy" alt="${escapeHtml(scene.name)}, ${theme}"></a>
${missing ? `<p>The native app does not have yet:</p><ul>${missing}</ul>` : ""}
</section>`;
}

export function reportPage(results: PictureResult[]): string {
  return `<!doctype html>
<html lang="en">
<meta charset="utf-8">
<title>Nibtree Native beside the current app</title>
<style>
body { font: 14px system-ui; margin: 24px; color-scheme: light dark; }
img { width: 100%; border: 1px solid GrayText; }
section { margin-bottom: 48px; }
</style>
<h1>Nibtree Native beside the current app</h1>
<p>The current app is its browser version with the header of the desktop app: no menu row, room for the window buttons.
The buttons themselves are in neither picture. Panels the native app does not have yet are closed.</p>
${results.map(section).join("\n")}
</html>
`;
}
