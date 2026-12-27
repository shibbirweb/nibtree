// The native app (native/Kit) has the tools of a window in Swift. This file holds what they are here; the test keeps it
// equal to toolDefs.ts, and ToolDefsTests.swift does so for the Swift side. When a tool changes, the test fails and
// prints the file as it has to be: put that in its place.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";
import type { McpUiToolDef } from "$lib/types";
import { UI_TOOLS } from "./toolDefs";

const NAME = "mcp-tool-cases.json";
const FOLDER = join(fileURLToPath(new URL(".", import.meta.url)), "../../../native/Kit/Tests/NibtreeKitTests/Fixtures");
const WIDTH = 100;

type Fields = Record<string, unknown>;

function byName(fields: Fields): [string, unknown][] {
  return Object.entries(fields).sort(([first], [second]) => (first < second ? -1 : 1));
}

/** A long text in lines of at most WIDTH characters. */
function cut(text: string): string[] {
  const lines: string[] = [];
  let line = "";
  for (const word of text.split(" ")) {
    if (line !== "" && line.length + 1 + word.length > WIDTH) {
      lines.push(line);
      line = "";
    }
    line += (line === "" ? "" : " ") + word;
  }
  return line === "" ? lines : [...lines, line];
}

function valueText(value: unknown): string {
  if (value && typeof value === "object" && !Array.isArray(value)) {
    return byName(value as Fields)
      .map(([name, inner]) => `${name} ${valueText(inner)}`)
      .join(" ");
  }
  return Array.isArray(value) ? "?" : String(value);
}

function toolLines(tool: McpUiToolDef): string[] {
  const effect = tool.destructive ? "destructive" : tool.readOnly ? "read only" : "writes";
  const schema = tool.inputSchema as { properties?: Record<string, Fields>; required?: string[] };
  const lines = [`${tool.title} | ${tool.category} | ${effect}`, ...cut(tool.description)];
  for (const [name, property] of byName(schema.properties ?? {}) as [string, Fields][]) {
    const rest = byName(property)
      .filter(([key]) => key !== "description" && key !== "enum")
      .map(([key, value]) => `${key}=${valueText(value)}`);
    lines.push(`> ${name}${schema.required?.includes(name) ? " (needed)" : ""}: ${rest.join(", ")}`);
    if (Array.isArray(property.enum)) {
      lines.push(...cut(`one of ${property.enum.join(", ")}`));
    }
    lines.push(...cut(String(property.description ?? "")));
  }
  return lines;
}

describe("native app", () => {
  it("has the tools of this one", () => {
    const about = "The MCP tools of a window, for ToolDefsTests.swift. Kept by src/lib/mcp/nativeCases.test.ts.";
    const cases = Object.fromEntries(UI_TOOLS.map((tool) => [tool.name, toolLines(tool)]));
    const wanted = `${JSON.stringify({ about, ...cases }, null, 1).replace(/\n ]/g, "]")}\n`;
    let held = "";
    try {
      held = readFileSync(join(FOLDER, NAME), "utf8");
    } catch {
      // Not made yet.
    }
    if (held !== wanted) {
      console.log(wanted.replace(/^/gm, `${NAME}> `));
    }
    expect(held === wanted, `${NAME} is out of date; what it has to be is printed above`).toBe(true);
  });
});
