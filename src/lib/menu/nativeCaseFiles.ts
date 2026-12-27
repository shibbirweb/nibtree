// Files that tests of both apps read, for the tests here that make them: nativeCases.test.ts and
// nativeSearchCases.test.ts.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { expect } from "vitest";

const FOLDER = join(fileURLToPath(new URL(".", import.meta.url)), "../../../native/Kit/Tests/NibtreeKitTests/Fixtures");
const WIDTH = 118;

/** A list of texts as JSON, as many on a line as fit. */
export function wrapped(texts: string[], indent: string): string {
  const lines: string[] = [];
  let line = "";
  for (const [index, text] of texts.entries()) {
    const next = JSON.stringify(text) + (index < texts.length - 1 ? "," : "");
    if (line !== "" && indent.length + line.length + 1 + next.length > WIDTH) {
      lines.push(line);
      line = next;
    } else {
      line = line === "" ? next : `${line} ${next}`;
    }
  }
  if (line !== "") {
    lines.push(line);
  }
  return lines.map((each) => indent + each).join("\n");
}

/** An object of lists of texts, wrapped. */
export function lists(about: string, content: Record<string, string[]>): string {
  const parts = Object.entries(content).map(
    ([name, texts]) => `  ${JSON.stringify(name)}: [\n${wrapped(texts, "    ")}\n  ]`,
  );
  return `{\n  "about": ${JSON.stringify(about)},\n${parts.join(",\n")}\n}\n`;
}

export function expectFile(name: string, wanted: string): void {
  let held = "";
  try {
    held = readFileSync(join(FOLDER, name), "utf8");
  } catch {
    // Not made yet.
  }
  if (held !== wanted) {
    console.log(wanted.replace(/^/gm, `${name}> `));
  }
  expect.soft(held === wanted, `${name} is out of date; what it has to be is printed above`).toBe(true);
}
