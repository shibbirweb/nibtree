<!-- AppShell in a parity scenario: its slots by the snippets' names; one the node does not have is left out. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import AppShell from "../../lib/components/AppShell.svelte";
  import type { Component } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as Record<string, never>);
  const slots = $derived<Record<string, NodeData[]>>(node.slots ?? {});
</script>

{#snippet slot(name: string)}
  {#each slots[name] ?? [] as child, index (index)}<Render node={child} />{/each}
{/snippet}

{#snippet header()}{@render slot("header")}{/snippet}
{#snippet banners()}{@render slot("banners")}{/snippet}
{#snippet leftBar()}{@render slot("leftBar")}{/snippet}
{#snippet sidebar()}{@render slot("sidebar")}{/snippet}
{#snippet editor()}{@render slot("editor")}{/snippet}
{#snippet bottom()}{@render slot("bottom")}{/snippet}
{#snippet right()}{@render slot("right")}{/snippet}
{#snippet rightBar()}{@render slot("rightBar")}{/snippet}
{#snippet statusBar()}{@render slot("statusBar")}{/snippet}

<AppShell
  {...given}
  header={slots.header && header}
  banners={slots.banners && banners}
  leftBar={slots.leftBar && leftBar}
  sidebar={slots.sidebar && sidebar}
  {editor}
  bottom={slots.bottom && bottom}
  right={slots.right && right}
  rightBar={slots.rightBar && rightBar}
  statusBar={slots.statusBar && statusBar}
/>
