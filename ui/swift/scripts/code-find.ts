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

function results({ search, flags = "", isPattern = false, replace = "" }: FindCase, text: string): object {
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
    return {};
  }
  const type = (query as unknown as { create(): QueryType }).create();
  const found: string[] = [];
  let put = "";
  let end = 0;
  const cursor = query.getCursor(state);
  for (let step = cursor.next(); !step.done; step = cursor.next()) {
    const match = step.value as Found;
    found.push(place(match));
    // An imprecise match stays as it is.
    if (match.precise !== false) {
      put += text.slice(end, match.from) + type.getReplacement(match);
      end = match.to;
    }
  }
  // At a space, so not in a character.
  const middle = Math.max(0, text.indexOf(" ", text.length / 2));
  const next = type.nextMatch(state, middle, middle);
  return { found: found.join(" "), next: next ? place(next) : "", put: put + text.slice(end) };
}

/** For each case what each text gives; none for a pattern that is a mistake. */
export function findResults(): string {
  const cases = findCases.map((given) => {
    const all = findTexts.map((text) => results(given, text));
    const isValid = all.every((result) => "found" in result);
    const { search, flags = "", isPattern = false, replace = "" } = given;
    return { search, flags, isPattern, replace, isValid, results: isValid ? all : [] };
  });
  return `${JSON.stringify({ texts: findTexts, cases }, null, 1)}\n`;
}
