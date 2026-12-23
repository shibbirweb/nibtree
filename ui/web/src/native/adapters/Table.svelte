<!-- A Table in a parity scenario: its rows are records with an `id` and a value for each column's id. The slot
     `cell-<column>`, or `cell` when there is none, is a template drawn for each of the column's cells, `$value` in its
     texts replaced by the row's value. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import Table from "../../lib/components/Table.svelte";
  import type { DataColumn } from "../../lib/logic/table";
  import type { Component, ComponentProps } from "svelte";

  type Entry = Record<string, string>;

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as unknown as ComponentProps<typeof Table<Entry>>);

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

<Table
  label={given.label}
  columns={given.columns ?? []}
  rows={given.rows ?? []}
  rowKey={(entry) => entry.id}
  selected={given.selected}
  multiple={given.multiple}
  selection={given.selection}
>
  {#snippet cell(entry, column)}{#each drawn(entry, column) as child, index (index)}<Render
        node={child}
      />{/each}{/snippet}
</Table>
