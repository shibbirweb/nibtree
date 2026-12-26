// The native app (native/Kit) works out a project's color in Swift. One file holds the colors of some projects for both
// apps; this test keeps it equal to badgeColor, and ProjectTintTests.swift does so for the Swift side.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";
import { projectTintFor } from "./projectTint";

interface TintCase {
  id: string;
  color: string;
}

describe("tint-cases.json", () => {
  it("has the color of every project in it", () => {
    const here = fileURLToPath(new URL(".", import.meta.url));
    const file = join(here, "../../../native/Kit/Tests/NibtreeKitTests/Fixtures/tint-cases.json");
    const { colors } = JSON.parse(readFileSync(file, "utf8")) as { colors: TintCase[] };
    expect(colors.length).toBeGreaterThan(5);
    expect(colors.map(({ id }) => ({ id, color: projectTintFor(true, id) }))).toEqual(colors);
  });
});
