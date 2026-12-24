/**
 * Reads changed file paths from standard input, one per line, and prints the ids of the parity scenarios to run, on
 * one line. Library files that belong to no one component are named in a warning on the run.
 *
 *     git diff --name-only HEAD^1 HEAD | bun scripts/swift-touched.ts
 */
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { swiftComponents } from "../ui/swift/scripts/coverage";
import { touchedLibrary } from "./swiftTouched";

const scenarioDir = join(import.meta.dir, "../ui/swift/parity");
const scenarioFiles = readdirSync(scenarioDir)
  .filter((fileName) => fileName.endsWith(".json"))
  .map((fileName) => {
    const scenarios = JSON.parse(readFileSync(join(scenarioDir, fileName), "utf8")) as { id: string }[];
    return { fileName, scenarioIds: scenarios.map((scenario) => scenario.id) };
  });
const changedFiles = (await Bun.stdin.text()).split("\n").filter(Boolean);
const { scenarioIds, sharedFiles } = touchedLibrary(changedFiles, swiftComponents(), scenarioFiles);
if (sharedFiles.length > 0) {
  console.error(`::warning::Shared by several components, so not matched here: ${sharedFiles.join(", ")}`);
}
console.log(scenarioIds.join(" "));
