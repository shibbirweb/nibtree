// Writes lists of words as Swift, for `code-words.ts`, within the 120 columns of the line standard.
import type { Completion } from "@codemirror/autocomplete";

const WIDTH = 120;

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
export function typed(name: string, options: Completion[]): string {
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

export function untyped(name: string, words: string[]): string {
  return `    static let ${name} = ${literal(words, "    ")}\n`;
}
