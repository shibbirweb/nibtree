// The badge before a word in a completion list: a letter in a color for its kind, as editor/panelThemes.ts gives
// CodeMirror's list. Keywords and words of the text have none.

export type CompletionType =
  | "function"
  | "method"
  | "property"
  | "class"
  | "variable"
  | "namespace"
  | "interface"
  | "type"
  | "enum"
  | "constant"
  | "keyword"
  | "text";

export interface CompletionItem {
  label: string;
  type?: CompletionType;
  /** The typed letters in the label, as [start, end). */
  ranges?: [number, number][];
}

export interface CompletionBadge {
  letter: string;
  /** The color's token. */
  token: string;
}

const BADGES: Partial<Record<CompletionType, CompletionBadge>> = {
  function: { letter: "f", token: "--warning" },
  method: { letter: "m", token: "--warning" },
  property: { letter: "p", token: "--warning" },
  class: { letter: "c", token: "--accent" },
  variable: { letter: "v", token: "--accent" },
  namespace: { letter: "n", token: "--accent" },
  interface: { letter: "i", token: "--success" },
  type: { letter: "t", token: "--success" },
  enum: { letter: "e", token: "--success" },
  constant: { letter: "c", token: "--danger" },
};

export function completionBadge(type: CompletionType | undefined): CompletionBadge | null {
  return (type && BADGES[type]) ?? null;
}
