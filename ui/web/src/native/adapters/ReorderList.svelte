<!-- A ReorderList in a parity scenario: its items are ids, and each item draws the slots named after its id:
     `row-<id>`, and `heading-<id>` and `detail-<id>` when it has them. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import ReorderList from "../../lib/components/ReorderList.svelte";
  import type { Component, ComponentProps } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as unknown as ComponentProps<typeof ReorderList<string>>);
</script>

{#snippet slot(name: string)}{#each node.slots?.[name] ?? [] as child, index (index)}<Render
      node={child}
    />{/each}{/snippet}

<ReorderList
  label={given.label}
  items={given.items ?? []}
  itemKey={(id) => id}
  onreorder={() => {}}
  dragBy={given.dragBy}
  maxHeight={given.maxHeight}
>
  {#snippet heading(id)}{@render slot(`heading-${id}`)}{/snippet}
  {#snippet row(id)}{@render slot(`row-${id}`)}{/snippet}
  {#snippet detail(id)}{@render slot(`detail-${id}`)}{/snippet}
</ReorderList>
