<!-- Dialog in a parity scenario: its slots as the dialog's snippets. The dim layer is `position: fixed`, so the box
     around it has layout containment: it fills that box (the parity frame's), not the window. `inert` keeps the focus
     out: a Dialog focuses its first field or button when it opens, and the Swift picture shows them at rest. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import Dialog from "../../lib/components/Dialog.svelte";
  import type { Component, ComponentProps } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  type Slots = "children" | "toolbar" | "sidebar" | "footnote" | "actions";
  const given = $derived((node.props ?? {}) as unknown as Omit<ComponentProps<typeof Dialog>, Slots>);
  const slots = $derived(node.slots ?? {});
</script>

{#snippet drawn(nodes: NodeData[])}{#each nodes as child, index (index)}<Render node={child} />{/each}{/snippet}
{#snippet toolbar()}{@render drawn(slots.toolbar ?? [])}{/snippet}
{#snippet sidebar()}{@render drawn(slots.sidebar ?? [])}{/snippet}
{#snippet footnote()}{@render drawn(slots.footnote ?? [])}{/snippet}
{#snippet actions()}{@render drawn(slots.actions ?? [])}{/snippet}

<div class="window" inert>
  <Dialog
    {...given}
    toolbar={slots.toolbar ? toolbar : undefined}
    sidebar={slots.sidebar ? sidebar : undefined}
    footnote={slots.footnote ? footnote : undefined}
    actions={slots.actions ? actions : undefined}
  >
    {@render drawn(node.children ?? [])}
  </Dialog>
</div>

<style>
  .window {
    position: absolute;
    inset: 0;
    contain: layout;
  }
</style>
