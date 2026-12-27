// Syntax highlighting for the library's editors by name, loaded on first use so only the grammars a screen shows
// end up in memory. The app passes its own language support through the editors' `extensions` instead.
import { LanguageSupport, StreamLanguage, type StreamParser } from "@codemirror/language";
import type { Extension } from "@codemirror/state";

export type CodeLanguage =
  | "plain"
  | "ts"
  | "js"
  | "svelte"
  | "html"
  | "css"
  | "json"
  | "md"
  | "python"
  | "rust"
  | "php"
  | "yaml"
  | "sql"
  | "go"
  | "java"
  | "xml"
  | "cpp"
  | "kotlin"
  | "csharp"
  | "swift"
  | "ruby"
  | "shell"
  | "toml"
  | "dockerfile"
  | "tsx";

/** A legacy CodeMirror 5 mode wrapped as language support. */
async function legacy(load: () => Promise<StreamParser<unknown>>): Promise<Extension> {
  return new LanguageSupport(StreamLanguage.define(await load()));
}

export async function languageSupport(language: CodeLanguage): Promise<Extension> {
  switch (language) {
    case "ts":
      return (await import("@codemirror/lang-javascript")).javascript({ typescript: true });
    case "tsx":
      return (await import("@codemirror/lang-javascript")).javascript({ typescript: true, jsx: true });
    case "js":
      return (await import("@codemirror/lang-javascript")).javascript({ jsx: true });
    case "svelte":
    case "html":
      return (await import("@codemirror/lang-html")).html();
    case "css":
      return (await import("@codemirror/lang-css")).css();
    case "json":
      return (await import("@codemirror/lang-json")).json();
    case "md":
      return (await import("@codemirror/lang-markdown")).markdown();
    case "python":
      return (await import("@codemirror/lang-python")).python();
    case "rust":
      return (await import("@codemirror/lang-rust")).rust();
    case "php":
      return (await import("@codemirror/lang-php")).php();
    case "yaml":
      return (await import("@codemirror/lang-yaml")).yaml();
    case "sql":
      return (await import("@codemirror/lang-sql")).sql();
    case "go":
      return (await import("@codemirror/lang-go")).go();
    case "java":
      return (await import("@codemirror/lang-java")).java();
    case "xml":
      return (await import("@codemirror/lang-xml")).xml();
    case "cpp":
      return (await import("@codemirror/lang-cpp")).cpp();
    case "kotlin":
      return legacy(async () => (await import("@codemirror/legacy-modes/mode/clike")).kotlin);
    case "csharp":
      return legacy(async () => (await import("@codemirror/legacy-modes/mode/clike")).csharp);
    case "swift":
      return legacy(async () => (await import("@codemirror/legacy-modes/mode/swift")).swift);
    case "ruby":
      return legacy(async () => (await import("@codemirror/legacy-modes/mode/ruby")).ruby);
    case "shell":
      return legacy(async () => (await import("@codemirror/legacy-modes/mode/shell")).shell);
    case "toml":
      return legacy(async () => (await import("@codemirror/legacy-modes/mode/toml")).toml);
    case "dockerfile":
      return legacy(async () => (await import("@codemirror/legacy-modes/mode/dockerfile")).dockerFile);
    default:
      return [];
  }
}
