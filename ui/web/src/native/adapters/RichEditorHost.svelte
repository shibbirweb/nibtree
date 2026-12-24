<!-- RichEditorHost in a parity scenario: `html` (text, or a list of pieces, so a long document fits the line standard)
     is put in the element `onready` hands out, in place of an editor. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import RichEditorHost from "../../lib/components/RichEditorHost.svelte";

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props ?? {}) as unknown as { label: string; html?: string | string[] });
  const html = $derived(Array.isArray(given.html) ? given.html.join("") : (given.html ?? ""));

  function mount(element: HTMLDivElement): void {
    element.innerHTML = html;
  }
</script>

{#key html}
  <RichEditorHost {...given} onready={mount} />
{/key}
