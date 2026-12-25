<!-- PeekPanel in a parity scenario: its `actions` slot as the buttons, its children as the content. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import PeekPanel from "../../lib/components/PeekPanel.svelte";
  import type { Component, ComponentProps } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as unknown as Omit<ComponentProps<typeof PeekPanel>, "children">);
</script>

<PeekPanel {...given}>
  {#snippet actions()}{#each node.slots?.actions ?? [] as child, index (index)}<Render node={child} />{/each}{/snippet}
  {#each node.children ?? [] as child, index (index)}<Render node={child} />{/each}
</PeekPanel>
