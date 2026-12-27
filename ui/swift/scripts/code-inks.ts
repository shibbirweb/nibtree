// Writes what the current app colors in the samples of the Swift library's code colors, for its tests to compare
// (`bun run ui:swift:inks`): the very grammars of src/lib/editor/languages.ts and the highlighters of its editor. Needs
// no browser. `Samples/sample.go` gives `Samples/sample.go.inks.json`: a line for each line, a letter for each unit.
// The colors of its brackets are in `sample.go.brackets.inks.json`, and what its fold arrows hide in
// `sample.go.folds.inks.json`: "6:46 10:0" from line 6 behind 46 units to line 10.
import { readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { ensureSyntaxTree, foldable } from "@codemirror/language";
import { EditorState } from "@codemirror/state";
import { highlightTree } from "@lezer/highlight";
import { bracketDecorations } from "../../../src/lib/editor/bracketColors";
import { languageFor } from "../../../src/lib/editor/languages";
import { codeHighlighters } from "../../web/src/lib/editor/highlighter";
import { findResults } from "./code-find";

const SAMPLES = fileURLToPath(new URL("../Tests/NibtreeCodeTests/Samples", import.meta.url));
const PATIENCE = 60_000;

/** The color rules of ui/web styles/code.css in their order, so the last one that a unit has wins. */
const INKS: [letter: string, matches: (classes: Set<string>) => boolean][] = [
  ["k", (classes) => classes.has("tok-keyword")],
  ["c", (classes) => classes.has("tok-bool") || classes.has("tok-atom")],
  ["o", (classes) => classes.has("tok-operator")],
  ["s", (classes) => classes.has("tok-string") || classes.has("tok-string2") || classes.has("tok-literal")],
  ["n", (classes) => classes.has("tok-number")],
  ["m", (classes) => classes.has("tok-comment")],
  ["t", (classes) => classes.has("tok-typeName") || classes.has("tok-className") || classes.has("tok-namespace")],
  [
    "f",
    (classes) =>
      (classes.has("tok-variableName") && classes.has("tok-definition")) ||
      classes.has("tok-function") ||
      classes.has("tok-macroName"),
  ],
  ["p", (classes) => classes.has("tok-propertyName") || classes.has("tok-labelName")],
  ["a", (classes) => classes.has("tok-meta")],
  ["g", (classes) => classes.has("tok-tagName")],
  ["r", (classes) => classes.has("tok-attributeName")],
  ["i", (classes) => classes.has("tok-invalid")],
];

function letterOf(classes: Set<string>): string {
  return INKS.findLast(([, matches]) => matches(classes))?.[0] ?? " ";
}

/** Bold is 1, italic 2 and underlined 4; a space for none. */
function styleOf(classes: Set<string>): string {
  const bold = classes.has("tok-heading") || classes.has("tok-strong") ? 1 : 0;
  const italic = classes.has("tok-comment") || classes.has("tok-emphasis") ? 2 : 0;
  const underlined = classes.has("tok-link") || classes.has("tok-url") ? 4 : 0;
  return String(bold + italic + underlined).replace("0", " ");
}

async function inksOf(fileName: string): Promise<{ inks: string; brackets: string; folds: string }> {
  const source = readFileSync(join(SAMPLES, fileName), "utf8");
  const state = EditorState.create({ doc: source, extensions: [await languageFor(fileName)] });
  // The whole document, not only what an editor would have in view.
  const tree = ensureSyntaxTree(state, state.doc.length, PATIENCE);
  if (!tree) {
    throw new Error(`${fileName} was not read to its end`);
  }
  const letters: string[] = Array(source.length).fill(" ");
  const styles: string[] = Array(source.length).fill(" ");
  highlightTree(tree, codeHighlighters, (from, to, text) => {
    const classes = new Set(text.split(" "));
    letters.fill(letterOf(classes), from, to);
    styles.fill(styleOf(classes), from, to);
  });
  // The colors of the brackets, 1 to 3, and x for one that nothing opened.
  const brackets: string[] = Array(source.length).fill(" ");
  bracketDecorations(state, [{ from: 0, to: source.length }]).between(0, source.length, (from, _to, mark) => {
    brackets[from] = String(mark.spec.class).endsWith("unmatched") ? "x" : String(mark.spec.class).slice(-1);
  });
  const place = (position: number): string => {
    const line = state.doc.lineAt(position);
    return `${line.number}:${position - line.from}`;
  };
  const folds: string[] = [];
  for (let number = 1; number <= state.doc.lines; number++) {
    const line = state.doc.line(number);
    const range = foldable(state, line.from, line.to);
    if (range) {
      folds.push(`${place(range.from)} ${place(range.to)}`);
    }
  }
  const byLine = (marks: string[]): string[] => {
    let start = 0;
    return source.split("\n").map((line) => {
      const marked = marks.slice(start, start + line.length).join("");
      start += line.length + 1;
      return marked.trimEnd();
    });
  };
  // Only Markdown has styles of its own: a comment is always italic.
  const hasStyles = styles.some((style, index) => style !== " " && letters[index] !== "m");
  const result = {
    inks: byLine(letters),
    ...(hasStyles ? { styles: byLine(styles) } : {}),
  };
  const file = (value: unknown): string => `${JSON.stringify(value, null, 1)}\n`;
  return { inks: file(result), brackets: file(byLine(brackets)), folds: file(folds) };
}

for (const fileName of readdirSync(SAMPLES).filter((name) => !name.endsWith(".inks.json"))) {
  const { inks, brackets, folds } = await inksOf(fileName);
  writeFileSync(join(SAMPLES, `${fileName}.inks.json`), inks);
  writeFileSync(join(SAMPLES, `${fileName}.brackets.inks.json`), brackets);
  writeFileSync(join(SAMPLES, `${fileName}.folds.inks.json`), folds);
  console.log(`wrote ${fileName}.inks.json`);
}
findResults().forEach((text, index) => writeFileSync(join(SAMPLES, `find.${index + 1}.inks.json`), text));
