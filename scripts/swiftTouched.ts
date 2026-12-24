/** Which of the Swift UI library's parity scenarios a change touches (the library job of native.yml). */

export interface TouchedLibrary {
  /** Ids of the touched components' own scenarios, for `bun run ui:swift:parity`. */
  scenarioIds: string[];
  /** Changed library files that belong to no one component: only a full match covers them. */
  sharedFiles: string[];
}

export interface ScenarioFile {
  /** `AppShell.limits.json` */
  fileName: string;
  scenarioIds: string[];
}

const LIBRARY = "ui/swift/Sources/NibtreeUI/";
const TOKENS = "ui/swift/Sources/NibtreeTokens/";
const SCENARIOS = "ui/swift/parity/";

/** The component a file is part of: `NTabStripParts.swift` belongs to TabStrip, not to Tab. */
function componentOf(fileName: string, components: string[]): string | null {
  const stem = fileName.replace(/^N(?=[A-Z])/, "").replace(/\..*$/, "");
  const owners = components.filter((name) => stem === name || new RegExp(`^${name}[A-Z0-9]`).test(stem));
  return owners.sort((left, right) => right.length - left.length)[0] ?? null;
}

export function touchedLibrary(
  changedFiles: string[],
  components: string[],
  scenarioFiles: ScenarioFile[],
): TouchedLibrary {
  const touched = new Set<string>();
  const sharedFiles: string[] = [];
  for (const filePath of changedFiles) {
    if (![LIBRARY, TOKENS, SCENARIOS].some((folder) => filePath.startsWith(folder))) {
      continue;
    }
    const fileName = filePath.split("/").at(-1) ?? "";
    const component = filePath.startsWith(TOKENS) ? null : componentOf(fileName, components);
    if (component) {
      touched.add(component);
    } else {
      sharedFiles.push(filePath);
    }
  }
  const scenarioIds = scenarioFiles
    .filter(({ fileName }) => touched.has(fileName.replace(/\..*$/, "")))
    .flatMap((file) => file.scenarioIds);
  return { scenarioIds, sharedFiles };
}
