<!-- A DataTable in a parity scenario: its rows are records of words with an `id`, a value for each column's id, and
     `strong: "true"` for a strong row. The slot `lead` is drawn in every row. The slot `cell-<column>`, or `cell` when
     there is none, is a template drawn for each of the column's cells, `$value` in its texts replaced by the row's
     value; without any the table shows the values. `field: true` stands for a filter field, which JSON cannot hold. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import DataTable from "../../lib/components/DataTable.svelte";
  import type { DataColumn } from "../../lib/logic/table";
  import type { Component, ComponentProps } from "svelte";

  type Entry = Record<string, string>;
  type Given = Omit<ComponentProps<typeof DataTable<Entry>>, "field"> & { field?: boolean };

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as unknown as Given);
  const field = $derived(given.field ? document.createElement("input") : null);
  const drawsCells = $derived(
    Object.keys(node.slots ?? {}).some((slot) => slot === "cell" || slot.startsWith("cell-")),
  );

  function filled(template: NodeData, value: string): NodeData {
    return {
      ...template,
      text: template.text?.replaceAll("$value", value),
      children: template.children?.map((child) => filled(child, value)),
    };
  }

  function drawn(entry: Entry, column: DataColumn): NodeData[] {
    const template = node.slots?.[`cell-${column.id}`] ?? node.slots?.cell ?? [];
    return template.map((child) => filled(child, entry[column.id] ?? ""));
  }
</script>

{#snippet leadSlot()}{#each node.slots?.lead ?? [] as child, index (index)}<Render node={child} />{/each}{/snippet}
{#snippet cellSlot(entry: Entry, column: DataColumn)}{#each drawn(entry, column) as child, index (index)}<Render
      node={child}
    />{/each}{/snippet}
{#snippet emptySlot()}{#each node.slots?.empty ?? [] as child, index (index)}<Render node={child} />{/each}{/snippet}

<DataTable
  label={given.label}
  columns={given.columns ?? []}
  rows={given.rows ?? []}
  rowKey={(entry) => entry.id}
  rowHeight={given.rowHeight}
  height={given.height}
  selected={given.selected}
  leadWidth={given.leadWidth}
  strong={(entry) => entry.strong === "true"}
  {field}
  lead={node.slots?.lead ? leadSlot : undefined}
  cell={drawsCells ? cellSlot : undefined}
  empty={emptySlot}
/>
