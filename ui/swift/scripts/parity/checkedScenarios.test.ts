import { join } from "node:path";
import { describe, expect, it } from "vitest";
import { checkedScenarios } from "./checkedScenarios";

describe("the parity scenarios", () => {
  it("try every prop and value of every Swift component, and the harness reads them all", () => {
    const { scenarios, problems } = checkedScenarios(join(__dirname, "../.."));
    expect(scenarios.length).toBeGreaterThan(100);
    expect(problems).toEqual([]);
  });
});
