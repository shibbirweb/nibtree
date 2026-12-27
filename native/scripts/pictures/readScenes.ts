// The scenes of native/scenes, by their names.
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { parseScene, type Scene } from "./scenes";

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
