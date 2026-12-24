<!-- CodeEditor in a parity scenario: its `value` may be a list of lines, so long code fits the line standard. The page
     is marked as waiting until the language has loaded and colored the code. -->
<script lang="ts">
  import { onMount } from "svelte";
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import CodeEditor from "../../lib/components/CodeEditor.svelte";
  import { languageSupport, type CodeLanguage } from "../../lib/editor/languages";

  interface Given {
    label: string;
    value: string | string[];
    language?: CodeLanguage;
  }

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props ?? {}) as unknown as Given);
  const value = $derived(Array.isArray(given.value) ? given.value.join("\n") : given.value);

  let waiting = $state(true);

  async function settle(): Promise<void> {
    await languageSupport(given.language ?? "plain");
    for (let frame = 0; frame < 3; frame += 1) {
      await new Promise((done) => requestAnimationFrame(done));
    }
    waiting = false;
  }

  onMount(() => {
    void settle();
  });
</script>

<div class="holder" data-waiting={waiting || undefined}>
  <CodeEditor {...given} {value} />
</div>

<style>
  .holder {
    display: contents;
  }
</style>
