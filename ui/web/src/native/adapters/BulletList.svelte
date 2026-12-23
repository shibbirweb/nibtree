<!-- BulletList in a parity scenario: its `item` slot is a template drawn for each item, `$value` in its texts replaced
     by the item; without the slot each item is its plain text. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import BulletList from "../../lib/components/BulletList.svelte";
  import type { Component } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as unknown as { items: string[]; label?: string; emptyText?: string });

  function filled(template: NodeData, value: string): NodeData {
    return {
      ...template,
      text: template.text?.replaceAll("$value", value),
      children: template.children?.map((child) => filled(child, value)),
    };
  }
</script>

<BulletList {...given}>
  {#snippet item(entry: string)}{#if node.slots?.item}{#each node.slots.item as child, index (index)}<Render
          node={filled(child, entry)}
        />{/each}{:else}{entry}{/if}{/snippet}
</BulletList>
