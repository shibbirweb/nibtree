// The native app (native/Kit) matches labels and sorts the Command Palette in Swift. search-cases.json holds what the
// code here gives for them; SearchCasesTests.swift reads it. When it is out of date the test prints it as it has to be.
import { describe, it } from "vitest";
import { fuzzyMatch } from "$lib/commands/fuzzy";
import { buildCommandSpecs, commandViews, paletteList } from "$lib/commands/registry";
import { menuSpec } from "./menuSpec";
import { menuState } from "./menuState";
import { expectFile, lists } from "./nativeCaseFiles";
import { WINDOW_CASES } from "./nativeCaseInputs";

const QUERIES = ["", "git", "git push", "fetch", "sc", "o", "file: ", "close", "> ", "toggle case", "zzz"];
/** The last one is of a later version. */
const RECENT = ["git.fetch", "file.save", "git.pull", "future.command"];

/** Each query with the targets it is looked for in. */
const FUZZY: [string, string[]][] = [
  ["gp", ["Git: Push", "Git: Pull", "GitHub: Open Page", "p g", "g"]],
  ["push git", ["Git: Push", "Git: Force Push", "Push"]],
  ["sc", ["Git: Stash Changes", "Git: Discard", "View: Sticky Scroll", "src/cart.ts", "SC", "Sc", "sC"]],
  ["tog", ["View: Toggle Case", "View: Photography"]],
  ["fb", ["fooBar", "foo1Bar", "FOOBAR", "f_b", "f$b", "f\\b", "f(b", "f]b"]],
  ["save", ["File: Save", "File: Save Workspace As", "Save"]],
  ["ab", ["xa Ab", "a1234b", "a12345678b", "aaaaaaaaaab", "a b a b ab", "ba"]],
  ["src/lib app", ["src/lib/App.svelte", "lib/src/app.ts"]],
  ["\u{FC}", ["Gr\u{FC}\u{DF}e", "Gru\u{308}\u{DF}e", "\u{DC}ber"]],
  ["u\u{308}", ["Gr\u{FC}\u{DF}e", "Gru\u{308}\u{DF}e"]],
  ["i", ["\u{130}stanbul", "\u{131}\u{15F}\u{131}k", "I"]],
  ["\u{130}", ["\u{130}stanbul", "istanbul"]],
  ["k", ["\u{212A}elvin", "\u{1F600} k", "\u{1F1E7}\u{1F1E9} kit"]],
  ["\u{1F600}", ["a\u{1F600}b", "\u{1F601}"]],
  ["\u{645}\u{644}\u{641}", ["\u{645}\u{644}\u{641}.txt", "\u{645}-\u{644}-\u{641}"]],
  ["\u{A0}a\u{FEFF}", ["a", "ba"]],
  ["", ["anything"]],
  ["a", ["", "\u{1C5}a", "1a", "\u{DF}a"]],
];

describe("the native app's search", () => {
  it("matches and sorts the same", () => {
    const views = commandViews(
      buildCommandSpecs(menuSpec("macos", "app")),
      menuState(WINDOW_CASES[0].inputs),
      WINDOW_CASES[0].inputs,
    );
    const palettes = QUERIES.map((query): [string, string[]] => {
      const { recent, other } = paletteList(views, query, RECENT, "macos");
      return [`palette ${query}`, [...recent, ...other].map((item) => item.commandId)];
    });
    const fuzzy = FUZZY.flatMap(([query, targets]) =>
      targets.map((target) => {
        const match = fuzzyMatch(query, target);
        return `${query} | ${match === null ? "-" : `${match.score} ${match.indices.join(",")}`} | ${target}`;
      }),
    );
    expectFile(
      "search-cases.json",
      lists("fuzzyMatch: query | score and places | target. paletteList: the commands in their order.", {
        fuzzy,
        recent: RECENT,
        ...Object.fromEntries(palettes),
      }),
    );
  });
});
