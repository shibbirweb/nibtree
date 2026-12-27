// The texts that `code-words.ts` asks the web for completions in, for the tests of the Swift code editor.
import type { CodeLanguage } from "../../web/src/lib/editor/languages";

export interface WordCase {
  language: CodeLanguage;
  /** `|` is the caret, behind a letter that was typed just now. */
  text: string;
  /** Ctrl+Space opens the list, instead of the letter. */
  asked?: boolean;
}

const code = [
  "const total = 1;",
  "const tableRows = [];",
  "function toTable(target) {",
  "  // theTotal",
  "  let state = target.tail;",
  "  ",
].join("\n");

export const wordCases: WordCase[] = [
  { language: "ts", text: code + "t|" },
  { language: "ts", text: code + "to|" },
  { language: "ts", text: code + "tT|" },
  { language: "ts", text: code + "ta|" },
  { language: "ts", text: code + "ot|" },
  { language: "ts", text: code + "tal|" },
  { language: "ts", text: code + "target.t|" },
  { language: "ts", text: code + "|", asked: true },
  { language: "ts", text: code + "// t|" },
  { language: "ts", text: code + '"t|"' },
  { language: "ts", text: "const r|" },
  { language: "ts", text: "cafés Émile _under $dollar 😀x été\né|" },
  { language: "ts", text: "value Value VALUE value1 value10 value2 _value $value value-x\nv|" },
  { language: "js", text: "const items = [];\nre|" },
  { language: "go", text: "package main\n\nfunc readAll() {\n\tre|\n}" },
  { language: "python", text: "def read_all(path):\n    return path\n\nre|" },
  { language: "python", text: 'import os\nprint("x")\nPr|' },
  { language: "python", text: "is_open = True\nis|", asked: true },
  { language: "sql", text: "SELECT name FROM selections WHERE se|" },
  { language: "sql", text: "SELECT s.|", asked: true },
  { language: "kotlin", text: "val total = 1\nva|" },
  { language: "csharp", text: "class Test {\n  pu|\n}" },
  { language: "ruby", text: "def total\n  de|\nend" },
  { language: "shell", text: "export TOTAL=1\nex|" },
  { language: "rust", text: "fn total() {}\nto|" },
  { language: "json", text: '{"total": 1, "to|"}' },
  { language: "md", text: "total words\nto|" },
  { language: "md", text: "total words\nto|", asked: true },
  { language: "plain", text: "total words\nto|" },
  { language: "plain", text: "alpha beta\n|", asked: true },
  { language: "css", text: "a { color: red; dis| }" },
  { language: "css", text: "a { display: in| }" },
  { language: "css", text: ":root { --main: red; --more: blue; }\na { color: var(--m|) }" },
  { language: "css", text: "a:ho| { }" },
  { language: "css", text: "@me|" },
  { language: "css", text: ".card { }\nta|" },
  { language: "css", text: "@media print { a { mar| } }" },
  { language: "html", text: '<div class="card">\n  <s|\n</div>' },
  { language: "html", text: "<div>\n  <p>text</p>\n  <ul><li></|" },
  { language: "html", text: "<div>\n  <|\n</div>" },
  { language: "html", text: "<input ty|>" },
  { language: "html", text: '<input type="d|">' },
  { language: "html", text: "<input type=|>" },
  { language: "html", text: "<head>\n  <m|\n</head>" },
  { language: "html", text: "<p>some words so|</p>" },
  { language: "html", text: "<div>|</div>", asked: true },
  { language: "html", text: "<script>\n  const size = 1;\n  s|\n</script>" },
  { language: "html", text: "<style>\n  a { pad| }\n</style>" },
  { language: "xml", text: "<note><to>x</|</note>" },
];
