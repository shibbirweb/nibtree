<!-- MarkdownEditor in a parity scenario: `source` (a list of lines) is what `getSource` returns, and the functions JSON
     cannot hold answer as the Swift harness's do. The page is marked as waiting until TipTap has drawn the document,
     and gives the keyboard back first, so no caret blinks in the picture. -->
<script lang="ts">
  import { onMount } from "svelte";
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import MarkdownEditor from "../../lib/components/MarkdownEditor.svelte";

  interface Given {
    label: string;
    docVersion: number;
    source: string[];
    initialScroll: number;
  }

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props ?? {}) as unknown as Given);
  const source = $derived(given.source.join("\n"));

  let holder: HTMLDivElement;
  let waiting = $state(true);

  /** TipTap takes the keyboard in the frame after it is ready. */
  async function settle(): Promise<void> {
    while (holder.querySelector(".status") || !holder.querySelector(".ProseMirror")) {
      await new Promise((done) => requestAnimationFrame(done));
    }
    for (let frame = 0; frame < 3; frame += 1) {
      await new Promise((done) => requestAnimationFrame(done));
    }
    if (document.activeElement instanceof HTMLElement) {
      document.activeElement.blur();
    }
    waiting = false;
  }

  onMount(() => {
    void settle();
  });
</script>

<div class="holder" bind:this={holder} data-waiting={waiting || undefined}>
  <MarkdownEditor
    label={given.label}
    docVersion={given.docVersion}
    getSource={() => source}
    initialScroll={given.initialScroll}
    linkContext={() => ({
      documentPath: "/demo/README.md",
      rootPath: "/demo",
      isInWorkspace: (absolutePath) => absolutePath.startsWith("/demo/"),
    })}
    loadImage={() => Promise.reject(new Error("Image not found"))}
    isDark={() => document.documentElement.getAttribute("data-theme") === "dark"}
    onedit={() => undefined}
    onlink={() => undefined}
  />
</div>

<style>
  .holder {
    display: contents;
  }
</style>
