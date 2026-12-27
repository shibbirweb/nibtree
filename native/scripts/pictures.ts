#!/usr/bin/env bun
/**
 * The screens of native/scenes in both apps. CI runs it (.github/workflows/native.yml):
 *
 *     bun native/scripts/pictures.ts web <demos> <out> [--binary <nibtree-browser>] [--assets <page folder>]
 *     bun native/scripts/pictures.ts compare <native pictures> <web pictures> <out>
 *
 * `web` draws the current app. The native app draws itself: `NibtreeNative --pictures native/scenes <demos> <out>`.
 * `compare` writes <out>/index.html with both pictures of each scene, their difference and the share that matches, and
 * a table into the job's summary. The match is a report, not a gate; a missing picture is an error.
 * native/scripts/make-demos.sh makes the demos.
 */
import { appendFileSync, copyFileSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { webkit } from "playwright";
import { sideBySidePng } from "../../ui/swift/scripts/parity/browser";
import { compare } from "../../ui/swift/scripts/parity/compare";
import { decodePng } from "../../ui/swift/scripts/parity/png";
import { pairPictures } from "./pictures/pairs";
import { percent, type PictureResult, reportPage, summaryTable } from "./pictures/report";
import { readScenes } from "./pictures/readScenes";
import { drawWebPictures } from "./pictures/webPictures";

const root = fileURLToPath(new URL("../..", import.meta.url));
const scenes = readScenes(join(root, "native/scenes"));

async function compareFolders(nativeFolder: string, webFolder: string, outFolder: string): Promise<void> {
  const pairs = pairPictures(scenes, readdirSync(nativeFolder), readdirSync(webFolder));
  for (const folder of ["native", "web", "both"]) {
    mkdirSync(join(outFolder, folder), { recursive: true });
  }
  const browser = await webkit.launch();
  const page = await browser.newPage();
  const results: PictureResult[] = [];
  for (const pair of pairs) {
    const nativeFile = join(nativeFolder, pair.fileName);
    const webFile = join(webFolder, pair.fileName);
    const [nativeBytes, webBytes] = [readFileSync(nativeFile), readFileSync(webFile)];
    const match = compare(decodePng(webBytes), decodePng(nativeBytes));
    const both = await sideBySidePng(page, webBytes.toString("base64"), nativeBytes.toString("base64"));
    copyFileSync(nativeFile, join(outFolder, "native", pair.fileName));
    copyFileSync(webFile, join(outFolder, "web", pair.fileName));
    writeFileSync(join(outFolder, "both", pair.fileName), Buffer.from(both, "base64"));
    results.push({ ...pair, match });
    console.log(`${percent(match).padStart(12)}  ${pair.fileName}`);
  }
  await browser.close();
  writeFileSync(join(outFolder, "index.html"), reportPage(results));
  if (process.env.GITHUB_STEP_SUMMARY) {
    appendFileSync(process.env.GITHUB_STEP_SUMMARY, summaryTable(results));
  }
}

const args = process.argv.slice(2);
function option(name: string, fallback: string): string {
  const index = args.indexOf(name);
  return resolve(index >= 0 ? (args.splice(index, 2)[1] ?? fallback) : fallback);
}
const binary = option("--binary", join(root, "src-tauri/target/debug/nibtree-browser"));
const assets = option("--assets", join(root, "build"));
const [command, ...folders] = args;
const paths = folders.map((folder) => resolve(folder));

if (command === "web" && paths.length === 2) {
  const problems = await drawWebPictures(scenes, { binary, assets }, paths[0], paths[1]);
  if (problems.length > 0) {
    console.error(problems.join("\n"));
    process.exit(1);
  }
} else if (command === "compare" && paths.length === 3) {
  await compareFolders(paths[0], paths[1], paths[2]);
} else {
  console.error("Usage: pictures.ts web <demos> <out> | pictures.ts compare <native> <web> <out>");
  process.exit(2);
}
