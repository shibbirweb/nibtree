<!-- AppHeader in a parity scenario: its `menuBar`, `start` and `end` slots; without a `menuBar` it has no menu row. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import AppHeader from "../../lib/components/AppHeader.svelte";
  import type { Component } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as Record<string, never>);
</script>

{#snippet menuBar()}{#each node.slots?.menuBar ?? [] as child, index (index)}<Render node={child} />{/each}{/snippet}
{#snippet start()}{#each node.slots?.start ?? [] as child, index (index)}<Render node={child} />{/each}{/snippet}
{#snippet end()}{#each node.slots?.end ?? [] as child, index (index)}<Render node={child} />{/each}{/snippet}

<AppHeader {...given} menuBar={node.slots?.menuBar ? menuBar : undefined} {start} {end} />
