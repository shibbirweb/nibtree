<!-- A VirtualList in a parity scenario: its items are `{ name?, row? }` records. Its `row` slot is a template drawn for
     each item, `$name` in its texts replaced by the item's name, with the item's `row` as more props. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import VirtualList from "../../lib/components/VirtualList.svelte";
  import type { Component, ComponentProps } from "svelte";

  interface Entry {
    name?: string;
    row?: NodeData["props"];
  }

  type Given = Omit<ComponentProps<typeof VirtualList>, "items" | "row" | "element"> & { items?: Entry[] };

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as unknown as Given);

  function named(template: NodeData, name: string): NodeData {
    return {
      ...template,
      text: template.text?.replaceAll("$name", name),
      children: template.children?.map((child) => named(child, name)),
    };
  }

  function drawn(entry: Entry): NodeData[] {
    return (node.slots?.row ?? []).map((template) => {
      const filled = named(template, entry.name ?? "");
      return { ...filled, props: { ...filled.props, ...entry.row } };
    });
  }
</script>

<VirtualList
  label={given.label}
  items={given.items ?? []}
  rowHeight={given.rowHeight}
  keepInView={given.keepInView}
  reveal={given.reveal}
  height={given.height}
>
  {#snippet row(entry)}{#each drawn(entry) as child, index (index)}<Render node={child} />{/each}{/snippet}
</VirtualList>
