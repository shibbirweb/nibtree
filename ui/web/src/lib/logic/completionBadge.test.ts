import { describe, expect, it } from "vitest";
import { completionBadge } from "./completionBadge";

describe("completionBadge", () => {
  it("gives a kind its letter and color", () => {
    expect(completionBadge("function")).toEqual({ letter: "f", token: "--warning" });
    expect(completionBadge("constant")).toEqual({ letter: "c", token: "--danger" });
  });

  it("gives keywords and words of the text none", () => {
    expect(completionBadge("keyword")).toBeNull();
    expect(completionBadge("text")).toBeNull();
    expect(completionBadge(undefined)).toBeNull();
  });
});
