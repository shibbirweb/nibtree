<!-- MarkdownPreview in a parity scenario: `source` (a list of lines) is what `getSource` returns, and the functions
     JSON cannot hold answer as the Swift harness's do. The page is marked as waiting until its Markdown is drawn, since
     the engine loads on first use. -->
<script lang="ts">
  import { LanguageSupport } from "@codemirror/language";
  import { onMount } from "svelte";
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import MarkdownPreview from "../../lib/components/MarkdownPreview.svelte";
  import { type CodeLanguage, languageSupport } from "../../lib/editor/languages";

  interface Given {
    label: string;
    docVersion: number;
    source: string[];
    visible: boolean;
    syncScroll: boolean;
    initialLine: number;
    highlighting: boolean;
  }

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props ?? {}) as unknown as Given);
  const source = $derived(given.source.join("\n"));

  /** The grammars the Swift library has too. */
  const LANGUAGES: Record<string, CodeLanguage> = { ts: "ts", js: "js", html: "html", md: "md", css: "css" };

  let holder: HTMLDivElement;
  let waiting = $state(true);

  async function loadParser(extension: string) {
    const support = await languageSupport(LANGUAGES[extension] ?? "plain");
    return support instanceof LanguageSupport ? support.language.parser : null;
  }

  function isDrawn(): boolean {
    const isEmpty = !given.visible || source.trim() === "";
    return !holder.querySelector(".status") && (isEmpty || holder.querySelector(".md-block") !== null);
  }

  onMount(() => {
    const observer = new MutationObserver(() => {
      waiting = waiting && !isDrawn();
    });
    observer.observe(holder, { childList: true, subtree: true });
    return () => observer.disconnect();
  });
</script>

<div class="holder" bind:this={holder} data-waiting={waiting || undefined}>
  <MarkdownPreview
    label={given.label}
    docVersion={given.docVersion}
    getSource={() => source}
    view={null}
    visible={given.visible}
    syncScroll={given.syncScroll}
    initialLine={given.initialLine}
    highlighting={given.highlighting}
    {loadParser}
    linkContext={() => ({
      documentPath: "/demo/README.md",
      rootPath: "/demo",
      isInWorkspace: (absolutePath) => absolutePath.startsWith("/demo/"),
    })}
    loadImage={() => Promise.reject(new Error("Image not found"))}
    isDark={() => document.documentElement.getAttribute("data-theme") === "dark"}
    onlink={() => undefined}
    ontoggletask={() => undefined}
  />
</div>

<style>
  .holder {
    display: contents;
  }
</style>
