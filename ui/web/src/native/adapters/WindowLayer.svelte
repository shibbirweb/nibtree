<!-- WindowLayer in a parity scenario. The layer is `position: fixed`, so the box around it has layout containment: it
     fills that box (the parity frame's), not the window. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import WindowLayer from "../../lib/components/WindowLayer.svelte";
  import type { Component, ComponentProps } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as unknown as Omit<ComponentProps<typeof WindowLayer>, "children">);
</script>

<div class="window">
  <WindowLayer {...given}>
    {#each node.children ?? [] as child, index (index)}<Render node={child} />{/each}
  </WindowLayer>
</div>

<style>
  .window {
    position: absolute;
    inset: 0;
    contain: layout;
  }
</style>
