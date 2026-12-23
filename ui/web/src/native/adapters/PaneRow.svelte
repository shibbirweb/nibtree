<!-- PaneRow in a parity scenario: each pane draws the node's slot named after its key. A scenario's JSON cannot hold a
     function, so `resizable: true` stands for an `onresize`, which puts handles between the panes. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import PaneRow from "../../lib/components/PaneRow.svelte";
  import type { Component } from "svelte";

  interface Given {
    panes: { key: string; share: number }[];
    focused?: string | null;
    resizeLabel?: string;
    resizable?: boolean;
  }

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as unknown as Given);
  const { resizable, ...rest } = $derived(given);
</script>

<PaneRow {...rest} onresize={resizable ? () => {} : undefined}>
  {#snippet pane(entry)}
    {#each node.slots?.[entry.key] ?? [] as child, index (index)}<Render node={child} />{/each}
  {/snippet}
</PaneRow>
