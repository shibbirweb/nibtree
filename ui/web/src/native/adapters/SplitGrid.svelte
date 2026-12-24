<!-- SplitGrid in a parity scenario: each group and each splitter draws the node's slot named after its id. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import SplitGrid from "../../lib/components/SplitGrid.svelte";
  import type { GridRect, GridSplitter } from "../../lib/logic/splitGrid";
  import type { Component } from "svelte";

  interface Given {
    groups: { id: string; rect: GridRect }[];
    splitters?: GridSplitter[];
    look?: "flat" | "rounded";
    focused?: string | null;
  }

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as unknown as Given);
</script>

{#snippet slot(name: string)}
  {#each node.slots?.[name] ?? [] as child, index (index)}<Render node={child} />{/each}
{/snippet}

<SplitGrid {...given}>
  {#snippet group(entry)}{@render slot(entry.id)}{/snippet}
  {#snippet splitter(line)}{@render slot(line.id)}{/snippet}
</SplitGrid>
