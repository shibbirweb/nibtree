// What CodeMirror finds and puts in for the cases of `code-find-cases.ts`, for the tests of the Swift find bar.
// `code-inks.ts` writes it, so `bun run ui:swift:inks` keeps both.
import { EditorState } from "@codemirror/state";
import { SearchQuery } from "@codemirror/search";
import { findCases, findTexts, type FindCase } from "./code-find-cases";

interface Found {
  from: number;
  to: number;
  precise?: boolean;
}

/** The parts of a query that `@codemirror/search` keeps to itself. */
interface QueryType {
  getReplacement(match: Found): string;
  nextMatch(state: EditorState, from: number, to: number): Found | null;
}

const place = ({ from, to, precise }: Found): string => `${from}-${to}${precise === false ? "~" : ""}`;

/** The matches that are written down: the first and the last ones, and how many there are. */
const FIRST = 10;
const LAST = 3;
const PUT = 5;

function results({ search, flags = "", isPattern = false, replace = "" }: FindCase, text: string): string[] | null {
  const state = EditorState.create({ doc: text });
  const query = new SearchQuery({
    search,
    replace,
    caseSensitive: flags.includes("c"),
    wholeWord: flags.includes("w"),
    regexp: isPattern,
    literal: !isPattern,
  });
  if (!query.valid) {
    return null;
  }
  const type = (query as unknown as { create(): QueryType }).create();
  const all: Found[] = [];
  const cursor = query.getCursor(state);
  for (let step = cursor.next(); !step.done; step = cursor.next()) {
    all.push(step.value as Found);
  }
  // Some empty matches are missing where a pattern goes over lines, so the test counts the others.
  const found = OVER_LINES.test(search) && isPattern ? all.filter(({ from, to }) => from < to) : all;
  const shown = found.filter((_, index) => index < FIRST || index >= found.length - LAST);
  // An imprecise match stays as it is.
  const put = found.filter(({ precise }) => precise !== false).slice(0, PUT);
  // At a space, so not in a character.
  const middle = Math.max(0, text.indexOf(" ", Math.floor(text.length / 2)));
  const next = type.nextMatch(state, middle, middle);
  return [
    `${found.length}: ${shown.map(place).join(" ")}`,
    next ? place(next) : "",
    ...put.map((match) => type.getReplacement(match)),
  ];
}

/** When `RegExpCursor` searches the whole text. */
const OVER_LINES = /\\[sWDnr]|\n|\r|\[\^/;

/** A value as JSON, cut into strings that fit into a line. */
function cut(value: unknown): string[] {
  const parts = [""];
  for (const letter of JSON.stringify(value)) {
    const longer = parts[parts.length - 1] + letter;
    if (JSON.stringify(longer).length > 110) {
      parts.push(letter);
    } else {
      parts[parts.length - 1] = longer;
    }
  }
  return parts;
}

/**
 * The texts, then for each case what each text gives; none for a pattern that is a mistake. In files of at most 300
 * lines, by their numbers.
 */
export function findResults(): string[] {
  const cases = findCases.map(({ search, flags = "", isPattern = false, replace = "" }) => {
    const all = findTexts.map((text) => results({ search, flags, isPattern, replace }, text));
    return { search, flags, isPattern, replace, results: all.filter((result) => result !== null) };
  });
  const files: string[][][] = [[]];
  let lines = 2;
  for (const parts of [findTexts, ...cases].map(cut)) {
    lines += parts.length + 2;
    if (lines > 295) {
      files.push([]);
      lines = parts.length + 4;
    }
    files[files.length - 1].push(parts);
  }
  return files.map((parts) => `${JSON.stringify(parts, null, 1)}\n`);
}
