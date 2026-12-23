<!-- A List in a parity scenario: its items are `{ id, name, heading?, row? }` records. Its `row` slot is a template
     drawn for each item, `$name` in its texts replaced by the item's name, with the item's `row` as more props and the
     row's `selected`; an item with `heading` takes the `heading` slot and cannot be picked. `field: true` stands for a
     filter field, which JSON cannot hold. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import List from "../../lib/components/List.svelte";
  import type { Component, ComponentProps } from "svelte";

  interface Entry {
    id: string;
    name: string;
    heading?: boolean;
    row?: NodeData["props"];
  }

  type Given = Omit<ComponentProps<typeof List>, "items" | "field"> & { items: Entry[]; field?: boolean };

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as unknown as Given);
  const field = $derived(given.field ? document.createElement("input") : null);

  function named(template: NodeData, name: string): NodeData {
    return {
      ...template,
      text: template.text?.replaceAll("$name", name),
      children: template.children?.map((child) => named(child, name)),
    };
  }

  function drawn(entry: Entry, selected: boolean): NodeData[] {
    const template = node.slots?.[entry.heading ? "heading" : "row"] ?? [];
    return template.map((child) => {
      const filled = named(child, entry.name);
      return { ...filled, props: { ...filled.props, ...entry.row, selected } };
    });
  }
</script>

<List
  label={given.label}
  items={given.items}
  itemKey={(entry) => entry.id}
  role={given.role}
  selected={given.selected}
  selection={given.selection}
  multiple={given.multiple}
  skip={(entry) => entry.heading ?? false}
  height={given.height}
  virtual={given.virtual}
  measure={given.measure}
  {field}
  fieldKeys={given.fieldKeys}
  follow={given.follow}
  clickActivates={given.clickActivates}
>
  {#snippet row(entry, state)}{#each drawn(entry, state.selected) as child, index (index)}<Render
        node={child}
      />{/each}{/snippet}
  {#snippet empty()}{#each node.slots?.empty ?? [] as child, index (index)}<Render node={child} />{/each}{/snippet}
</List>
