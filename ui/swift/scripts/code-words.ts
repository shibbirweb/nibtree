// Writes the words that the completion of the Swift code editor offers (`bun run ui:swift:words`): the keywords, tags,
// attributes and properties of the web's own language packages, and what the web gives for some texts, for the tests to
// compare. Snippets become their keyword, and the names of a scope are left out: they are words of the text already.
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import type { Completion, CompletionContext, CompletionSource } from "@codemirror/autocomplete";
import { wordCases, type WordCase } from "./code-word-cases";
import cssNames from "../../../node_modules/happy-dom/lib/css/declaration/CSSPropertyList.js";

// Where the web finds the names of the CSS properties: a page's own list depends on the browser, this one does not.
const names = Object.values(cssNames.kebabCase as Record<string, string>);
const style = Object.fromEntries(names.map((name) => [name, ""]));
Object.assign(globalThis, { document: { body: { style }, documentElement: { style: {} } } });

const { CompletionContext: Context, autocompletion, completeFromList } = await import("@codemirror/autocomplete");
const { ensureSyntaxTree } = await import("@codemirror/language");
const { EditorState } = await import("@codemirror/state");
const { cssCompletionSource, css } = await import("@codemirror/lang-css");
const { html } = await import("@codemirror/lang-html");
const { languageSupport } = await import("../../web/src/lib/editor/languages");
const { windowWords, wordPattern } = await import("../../../src/lib/editor/wordCompletion");
type State = InstanceType<typeof EditorState>;
type Language = Parameters<typeof languageSupport>[0];

const path = (name: string): string => fileURLToPath(new URL(name, import.meta.url));
const LISTS = path("../Sources/NibtreeCode/NCodeOfferLists.swift");
const RESULTS = path("../Tests/NibtreeCodeTests/Offers.json");
const WIDTH = 120;
/** So many rows of each case are compared. */
const ROWS = 40;

// The sources

function sourcesOf(state: State, position: number): CompletionSource[] {
  return state
    .languageDataAt<CompletionSource | readonly (string | Completion)[]>("autocomplete", position)
    .map((source) => (typeof source === "function" ? source : completeFromList(source)))
    .filter((source) => source.name !== "localCompletionSource");
}

/** A snippet is its keyword here. */
function plain(options: readonly Completion[]): Completion[] {
  const seen = new Set<string>();
  return options.flatMap(({ label, type, apply, boost }) => {
    const isSnippet = typeof apply === "function" || (type === "keyword" && seen.has(label));
    if (isSnippet && seen.has(label)) {
      return [];
    }
    seen.add(label);
    return [{ label, type, boost, ...(typeof apply === "string" ? { apply } : {}) }];
  });
}

async function optionsAt(marked: string, extension: Parameters<typeof EditorState.create>[0]): Promise<Completion[]> {
  const position = marked.indexOf("|");
  const state = EditorState.create({ ...extension, doc: marked.replace("|", "") });
  ensureSyntaxTree(state, state.doc.length, 10_000);
  for (const source of sourcesOf(state, position)) {
    const result = await source(new Context(state, position, true));
    if (result?.options.length) {
      return plain(result.options);
    }
  }
  return [];
}

// The lists

function lines(words: string[], indent: string): string {
  const all: string[] = [];
  let line = indent;
  const end = (): void => {
    all.push(`${line}\\`);
    line = indent;
  };
  for (const word of words) {
    let rest = word;
    if (line !== indent && line.length + rest.length + 3 > WIDTH) {
      end();
    }
    // The values of an attribute may need more than a line.
    while (indent.length + rest.length + 3 > WIDTH) {
      const cut = rest.lastIndexOf(",", WIDTH - indent.length - 2) + 1;
      line += rest.slice(0, cut);
      end();
      rest = rest.slice(cut);
    }
    line += `${rest} `;
  }
  return [...all, line.trimEnd()].join("\n");
}

function literal(words: string[], indent: string): string {
  const wrong = words.find((word) => /[\s"\\]/.test(word));
  if (wrong !== undefined) {
    throw new Error(`"${wrong}" cannot be in a list`);
  }
  return `"""\n${lines(words, `${indent}    `)}\n${indent}    """`;
}

/** Words of one kind beside each other are one entry, in the order of the web. */
function typed(name: string, options: Completion[]): string {
  const runs: { type: string; words: string[] }[] = [];
  for (const { label, type = "" } of options) {
    const last = runs.at(-1);
    if (last?.type === type) {
      last.words.push(label);
    } else {
      runs.push({ type, words: [label] });
    }
  }
  if (!runs.length) {
    throw new Error(`${name} has no words`);
  }
  const entries = runs.map(({ type, words }) => `        ("${type}", ${literal(words, "        ")}),\n`);
  return `    static let ${name}: [(kind: String, words: String)] = [\n${entries.join("")}    ]\n`;
}

function untyped(name: string, words: string[]): string {
  return `    static let ${name} = ${literal(words, "    ")}\n`;
}

const labels = (options: Completion[]): string[] => options.map(({ label }) => label);
const page = { extensions: [html()] };

/** An attribute with the values it may have, `~` for a space in one. */
async function attribute(name: string, tag: string): Promise<string> {
  const values = await optionsAt(`<${tag} ${name}="|"></${tag}>`, page);
  const isListed = values.length > 0 && values.every(({ type }) => type === "constant");
  return isListed ? `${name}=${[...new Set(labels(values))].join(",").replaceAll(" ", "~")}` : name;
}

async function pageLists(): Promise<string[]> {
  const tags = labels(await optionsAt("|", page))
    .filter((label) => /^<\w/.test(label))
    .map((label) => label.slice(1));
  // A tag that is none has only the attributes of all.
  const common = labels(await optionsAt("<nothing |></nothing>", page));
  const attributes: string[] = [];
  const children: string[] = [];
  for (const tag of tags) {
    const all = labels(await optionsAt(`<${tag} |></${tag}>`, page));
    const own = all.slice(0, all.length - common.length);
    if (own.length) {
      attributes.push(`${tag}:`, ...(await Promise.all(own.map((name) => attribute(name, tag)))), ";");
    }
    // A script has words of its own there.
    const inside = (await optionsAt(`<${tag}><|</${tag}>`, page))
      .filter(({ label, type }) => type === "type" && !label.startsWith("/"))
      .map(({ label }) => label);
    if (inside.length && inside.length < tags.length / 2) {
      children.push(`${tag}:`, ...inside, ";");
    }
  }
  return [
    untyped("tags", tags),
    untyped("commonAttributes", await Promise.all(common.map((name) => attribute(name, "nothing")))),
    untyped("attributes", attributes),
    untyped("children", children),
  ];
}

async function writeLists(): Promise<void> {
  const list = async (language: Language, marked = "|"): Promise<Completion[]> =>
    optionsAt(marked, { extensions: [await languageSupport(language)] });
  const sheet = { extensions: [css().language.data.of({ autocomplete: cssCompletionSource }), css().language] };
  const parts = [
    typed("typescript", await list("ts")),
    typed("javascript", await list("js")),
    typed("go", await list("go")),
    typed("python", await list("python")),
    typed("sql", await list("sql")),
    typed("kotlin", await list("kotlin")),
    typed("csharp", await list("csharp")),
    typed("ruby", await list("ruby")),
    typed("shell", await list("shell")),
    typed("cssProperties", await optionsAt("a { c| }", sheet)),
    typed("cssValues", await optionsAt("a { color: r| }", sheet)),
    typed("cssPseudoClasses", await optionsAt("a:h| { }", sheet)),
    typed("cssRules", await optionsAt("@m|", sheet)),
    typed("cssTags", await optionsAt("a|", sheet)),
    ...(await pageLists()),
  ];
  const head =
    "// Written by `bun run ui:swift:words` from the web's language packages. Do not edit it by hand.\n\n" +
    "/// The words that languages always have, in the web's order: beside each other those of one kind.\n";
  const texts = [parts.slice(0, 9), parts.slice(9)];
  const files = [LISTS, LISTS.replace(".swift", "+Pages.swift")];
  writeFileSync(files[0], `${head}enum NCodeOfferLists {\n${texts[0].join("\n")}}\n`);
  writeFileSync(files[1], `${head}extension NCodeOfferLists {\n${texts[1].join("\n")}}\n`);
  for (const file of files) {
    const count = readFileSync(file, "utf8").split("\n").length;
    if (count > 301) {
      throw new Error(`${file} has ${count} lines, more than 300`);
    }
    console.log(`wrote ${file}`);
  }
}

// What the web gives

/** As in `src/lib/editor/features.ts`. */
function nearWords(language: Language): CompletionSource {
  return (context: CompletionContext) => {
    if (!context.explicit && (language === "plain" || language === "md")) {
      return null;
    }
    const signs = context.state.languageDataAt<string>("wordChars", context.pos)[0] ?? "";
    const pattern = wordPattern(signs);
    const token = context.matchBefore(new RegExp(`${pattern.source}$`, pattern.unicode ? "u" : ""));
    if (!token && !context.explicit) {
      return null;
    }
    const from = token ? token.from : context.pos;
    const options = windowWords(context.state.doc, context.pos, pattern, from).map((label) => ({ label }));
    return { from, options };
  };
}

interface Row {
  completion: Completion;
  match: readonly number[];
}

/** The list that `autocompletion` makes of its sources. Its field and its plugin need no page, only a view's shape. */
async function rowsOf({ language, text, asked = false }: WordCase): Promise<Row[]> {
  const position = text.indexOf("|");
  const doc = text.replace("|", "");
  const support = await languageSupport(language);
  const bare = EditorState.create({ doc, extensions: [support] });
  ensureSyntaxTree(bare, doc.length, 10_000);
  const override = [...sourcesOf(bare, position), nearWords(language)].map(
    (source): CompletionSource =>
      async (context) => {
        const result = await source(context);
        return result && { ...result, options: plain(result.options) };
      },
  );
  const completion = autocompletion({ override });
  const parts = completion as unknown as { create?: unknown; provides?: unknown; plugin?: unknown }[];
  const field = parts.find((part) => "updateF" in part) as never;
  const plugin = parts.find((part) => typeof part.create === "function" && !("updateF" in part)) as unknown as {
    create: (view: unknown, argument?: unknown) => { update: (update: unknown) => void };
  };
  let state = EditorState.create({ doc, selection: { anchor: position }, extensions: [support, completion] });
  ensureSyntaxTree(state, doc.length, 10_000);
  const view = {
    get state() {
      return state;
    },
    dispatch(spec: Parameters<State["update"]>[0]) {
      const startState = state;
      const transaction = startState.update(spec);
      state = transaction.state;
      worker.update({
        state,
        startState,
        transactions: [transaction],
        docChanged: transaction.docChanged,
        selectionSet: transaction.selection !== undefined,
      });
    },
  };
  const worker = plugin.create(view, undefined);
  if (asked) {
    const { startCompletion } = await import("@codemirror/autocomplete");
    startCompletion(view as never);
  } else {
    // The letter before the caret is typed again.
    const last = doc.slice(position - 1, position);
    const before = EditorState.create({
      doc: doc.slice(0, position - 1) + doc.slice(position),
      selection: { anchor: position - 1 },
      extensions: [support, completion],
    });
    state = before;
    view.dispatch({
      changes: { from: position - 1, insert: last },
      selection: { anchor: position },
      userEvent: "input.type",
    });
  }
  // It opens after a moment, or not at all.
  for (let wait = 0; wait < 50; wait++) {
    await new Promise((resolve) => setTimeout(resolve, 20));
    const open = (state.field(field) as { open: { options: Row[] } | null }).open;
    if (open) {
      return open.options;
    }
  }
  return [];
}

async function writeResults(): Promise<void> {
  const results: (WordCase & { count: number; rows: string[] })[] = [];
  for (const given of wordCases) {
    const rows = await rowsOf(given);
    results.push({
      ...given,
      count: rows.length,
      rows: rows.slice(0, ROWS).map(({ completion, match }) => {
        const { label, type = "", apply = "" } = completion;
        return [label, type, apply, match.join(" ")].join("\t");
      }),
    });
  }
  writeFileSync(RESULTS, `${JSON.stringify(results, null, 1)}\n`);
  console.log(`wrote ${RESULTS}: ${results.map(({ count }) => count).join(" ")}`);
}

await writeLists();
await writeResults();
